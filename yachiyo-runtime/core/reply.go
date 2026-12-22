package core

import (
	"errors"
	"time"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-runtime/prompt"
	"yachiyo/yachiyo-runtime/schedule"
	"yachiyo/yachiyo-shared/action"
	"yachiyo/yachiyo-shared/address"
	"yachiyo/yachiyo-shared/trigger"
	"yachiyo/yachiyo-util/yerror"
)

type userJob struct {
	msg        trigger.UserMessage
	compressed bool
	decided    bool //exhaustruct:optional
}

func (userJob) isJob() {}

type initiativeJob struct {
	compressed bool
}

func (initiativeJob) isJob() {}

type scheduledJob struct {
	item       schedule.Item
	compressed bool //exhaustruct:optional
}

func (scheduledJob) isJob() {}

type reply struct {
	cause prompt.Cause
	addr  address.Address
	out   output
	sent  []sentMessage
	err   error
}

func (reply) isResult() {}

type decisionReply struct {
	userJob userJob
	reply   bool
	err     error
}

func (decisionReply) isResult() {}

type sentMessage struct {
	Address   address.Address
	Content   []string
	Timestamp time.Time
}

func (c *Core) startDecision(j userJob) {
	state, instruction := prompt.BuildDecision(c.state.Snapshot(), j.msg, c.opts.Nickname, c.opts.Decision.Aliases)

	c.busy = true
	go func() {
		decisionToReply, err := decide(c.ctx, c.llm.Decision, state, instruction, c.opts.Decision.Threshold)
		c.send(decisionReply{userJob: j, reply: decisionToReply, err: err})
	}()
}

func (c *Core) startUser(j userJob) {
	t := prompt.PassiveTrigger(j.msg, c.opts.Nickname)

	if !j.compressed && c.checkTokenThreshold(85, len(t.Content)) {
		ylog.Warn("Context too big.(85%%) Compressing, please wait...")
		j.compressed = true
		c.queue = append([]job{compressJob{}, j}, c.queue...)
		return
	}

	snap := c.state.Snapshot()

	userMessage := event.UserMessage{
		Meta:     c.newMeta(snap, j.msg.Timestamp),
		Content:  j.msg.Content,
		Author:   j.msg.Author,
		Platform: j.msg.Platform,
		Address:  j.msg.Address,

		IsGroup:              j.msg.IsGroup,
		IsGroupDirectRelated: j.msg.IsGroupDirectRelated,
	}

	ylog.Info("Now processing user message [%v]", prompt.UserMessage(userMessage))
	// The trigger already contains this message. Snapshot only the preceding history.
	window := c.conv.Window()
	if err := c.record(userMessage); err != nil {
		ylog.Error("UserMessage history appended error: %s", err)
		c.hub.Deliver(errorAction(yerror.ErrMessageStore, j.msg.Address))
		return
	}

	c.startGenerate(t, j.msg.Address, window)
}

func (c *Core) startInitiative(j initiativeJob) {
	if !j.compressed && c.checkTokenThreshold(85, 0) {
		ylog.Success("Context too big.(85%%) Compressing, please wait...")
		j.compressed = true
		c.queue = append([]job{compressJob{}, j}, c.queue...)
		return
	}

	ylog.Info("Initiative Message triggered.")

	// Check if this trigger vaild.
	window := c.conv.Window()
	if len(window.Events) == 0 {
		ylog.Warn("Not histories found, skip this turn")
		return
	}

	addr, ok := conversation.LastUserAddress(window.Events)
	if ok == false {
		ylog.Warn("Can't find last user address, ignore this turn")
		return
	}

	c.startGenerate(prompt.InitiativeTrigger(), addr, window)
}

func (c *Core) startScheduled(j scheduledJob) {
	if !j.compressed && c.checkTokenThreshold(85, len(j.item.Content)) {
		j.compressed = true
		c.queue = append([]job{compressJob{}, j}, c.queue...)
		return
	}
	c.startGenerate(prompt.ScheduledTrigger(j.item), address.Address{}, c.conv.Window())
}

func (c *Core) startGenerate(t prompt.Trigger, addr address.Address, window conversation.Window) {
	snap := c.state.Snapshot()
	clients := c.hub.Clients()
	prompts := prompt.Build(prompt.Input{
		Clients:      clients,
		Trigger:      t,
		Nickname:     c.opts.Nickname,
		SystemPrompt: c.opts.SystemPrompt,
		Window:       window,
		State:        snap,
	})

	c.state.Touch(time.Now())

	var sent []sentMessage
	tools := getTools(c.ctx, snap, t.Cause, &sent, c.hub, c.requestSchedule, clients)
	c.busy = true
	go func() {
		out, err := generate(c.ctx, c.llm.Chat, prompts, tools, snap.Concerns)
		c.send(reply{cause: t.Cause, addr: addr, out: out, sent: sent, err: err})
	}()
}

func (c *Core) finishDecision(r decisionReply) {
	if r.err != nil {
		ylog.Error("Failed to decide, skip: %v", r.err)
		return
	}

	if r.reply {
		r.userJob.decided = true
		c.queue = append([]job{r.userJob}, c.queue...)
	}
}

func (c *Core) finishReply(r reply) {
	var typ string
	switch r.cause {
	case prompt.Passive:
		typ = "passive"
	case prompt.Initiative:
		typ = "initiative"
	case prompt.Scheduled:
		typ = "scheduled"
	}

	if r.err == nil {
		c.state.Apply(r.out.Change)
	}

	// After processed, store the assistant message
	snap := c.state.Snapshot()
	for _, m := range r.sent {
		if err := c.record(event.AssistantMessage{
			Meta:       c.newMeta(snap, m.Timestamp),
			Content:    m.Content,
			Address:    m.Address,
			Initiative: r.cause == prompt.Initiative,
		}); err != nil {
			ylog.Error("<%s reply> history appended error: %s", typ, err)
			if r.addr.Content != "" {
				c.hub.Deliver(errorAction(yerror.ErrMessageStore, r.addr))
			}
		}
	}

	if r.err != nil {
		ylog.Error("Process <%s> failed: %s", typ, r.err)
		if r.addr.Content != "" {
			c.hub.Deliver(errorAction(r.err, r.addr))
		}
		return
	}

	ylog.Success("Yachiyo(%s): %#v", typ, r.out.Thoughts)

	if c.checkTokenThreshold(70, 0) {
		ylog.Warn("Context too big.(70%%) Start a async compression task.")
		c.queue = append([]job{compressJob{}}, c.queue...)
	}
}

func errorAction(err error, addr address.Address) action.Action {
	code := action.ErrMessageProcess

	switch {
	case errors.Is(err, yerror.ErrLLMChoice):
		code = action.ErrLLMChoiceEmpty
	case errors.Is(err, yerror.ErrLLMGenerate):
		code = action.ErrLLMGenerate
	case errors.Is(err, yerror.ErrMessageStore):
		code = action.ErrMessageStore
	}

	return &action.Error{
		Code:    code,
		Message: err.Error(),
		Address: addr,
	}
}
