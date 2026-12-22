package core

import (
	"context"
	"errors"
	"fmt"
	"time"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/hub"
	"yachiyo/yachiyo-runtime/llm"
	"yachiyo/yachiyo-runtime/schedule"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-runtime/store"
	"yachiyo/yachiyo-shared/trigger"
	"yachiyo/yachiyo-util/logger"
)

var ylog = logger.New("Yachiyo.Core")

// Options defines a series of data, usually read only once.
type Options struct {
	Nickname       string
	Decision       llm.DecisionOptions
	SystemPrompt   string
	CompressPrompt string
	Personality    state.BigFive
	Energy         state.Energy
}

// Deps, which is also called dependencies, holds some usable
// behavior components.
type Deps struct {
	Store      store.Store
	LLM        llm.Clients
	Hub        hub.Hub
	Initiative InitiativePolicy //exhaustruct:optional
}

type Core struct {
	opts     Options
	llm      llm.Clients
	store    store.Store
	conv     *conversation.Conversation
	state    *state.State
	schedule schedule.Schedule

	inbox      chan trigger.Trigger
	stopped    chan struct{}
	hub        hub.Hub
	initiative InitiativePolicy

	results          chan result
	scheduleRequests chan scheduleRequest
	queue            []job //exhaustruct:optional
	busy             bool  //exhaustruct:optional

	ctx context.Context //exhaustruct:optional
}

func New(opts Options, deps Deps) (*Core, error) {
	if len(deps.LLM.Chat) == 0 {
		return nil, errors.New("core: Chat LLM Client is required")
	}
	if len(deps.LLM.Decision) == 0 {
		ylog.Warn("core decision LLM Client not set, skip non-related group messages")
	}
	if deps.Store == nil {
		return nil, errors.New("core: Store is required")
	}
	if deps.Hub == nil {
		return nil, errors.New("core: Hub is required")
	}
	policy := deps.Initiative
	if policy == nil {
		policy = NeverInitiative{}
		ylog.Warn("core initiative policy not set, default to NeverInitiative")
	}

	var core *Core

	restored, err := deps.Store.Load()
	if err != nil {
		return nil, fmt.Errorf("storage restored error: %w", err)
	}

	snap := state.Initial(opts.Personality, time.Now())
	elapsed := time.Duration(0)
	var sequence int64
	if cp := restored.Checkpoint; cp != nil {
		snap = cp.State
		elapsed = time.Since(cp.SavedAt)
		sequence = cp.Sequence
	}

	conv := conversation.Restore(restored.Events, restored.Summary, sequence)
	ylog.Success("Now history sequence at %v.", conv.Sequence())
	st := state.Restore(opts.Personality, opts.Energy, snap)
	if err := st.Advance(elapsed, time.Now()); err != nil {
		return nil, fmt.Errorf("state advanced error: %w", err)
	}

	core = &Core{
		opts:     opts,
		llm:      deps.LLM,
		store:    deps.Store,
		conv:     conv,
		state:    st,
		schedule: schedule.New(restored.Schedules),

		results:          make(chan result, 1),
		scheduleRequests: make(chan scheduleRequest),
		inbox:            make(chan trigger.Trigger, 2048),
		stopped:          make(chan struct{}),
		hub:              deps.Hub,
		initiative:       policy,
	}

	ylog.Success("Successfully restored/created checkpoint and histories.")

	return core, nil
}

func (c *Core) Dispatch(t trigger.Trigger) {
	select {
	case c.inbox <- t:
	case <-c.stopped:
	}
}
