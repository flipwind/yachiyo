package core

import (
	"fmt"
	"time"
	"uuid"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-runtime/store"
)

func (c *Core) newMeta(snap state.Snapshot, t time.Time) event.Meta {
	return event.Meta{
		ID:        uuid.NewV7(),
		Sequence:  c.conv.NextSequence(),
		Timestamp: t,
		Snapshot:  snap,
	}
}

func (c *Core) checkpoint() error {
	return c.store.SaveCheckpoint(store.Checkpoint{
		SavedAt:  time.Now(),
		State:    c.state.Snapshot(),
		Sequence: c.conv.Sequence(),
	})
}

func (c *Core) saveCheckpoint() {
	if err := c.checkpoint(); err != nil {
		ylog.Error("Checkpoint saving error: %v", err)
	}
}

func (c *Core) record(e event.Event) error {
	if err := c.store.Append(e); err != nil {
		return fmt.Errorf("storage saving event error: %w", err)
	}

	c.conv.Append(e)
	return nil
}

func (c *Core) commitSummary(summary conversation.Summary) error {
	if err := c.store.SaveSummary(summary); err != nil {
		return fmt.Errorf("storage saving summary error: %w", err)
	}

	c.conv.SetSummary(summary)
	return nil
}
