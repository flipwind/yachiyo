package core

import (
	"context"
	"fmt"
	"time"
	"uuid"
	"yachiyo/yachiyo-runtime/schedule"
)

type scheduleOperation int

const (
	scheduleAdd scheduleOperation = iota
	scheduleDelete
	scheduleGet
)

type scheduleRequest struct {
	operation scheduleOperation
	item      schedule.Item //exhaustruct:optional
	id        uuid.UUID     //exhaustruct:optional
	response  chan scheduleResponse
}

type scheduleResponse struct {
	items   []schedule.Item //exhaustruct:optional // exist if get successfully
	created schedule.Item   //exhaustruct:optional // exist if added successfully
	deleted bool            //exhaustruct:optional // true if deleted succcessfully
	err     error           //exhaustruct:optional // not nil if err exists
}

func (c *Core) requestSchedule(ctx context.Context, req scheduleRequest) scheduleResponse {
	select {
	case c.scheduleRequests <- req:
	case <-ctx.Done():
		return scheduleResponse{err: ctx.Err()}
	}
	select {
	case response := <-req.response:
		return response
	case <-ctx.Done():
		return scheduleResponse{err: ctx.Err()}
	}
}

func (c *Core) handleScheduleRequest(req scheduleRequest) {
	response := scheduleResponse{}
	switch req.operation {
	case scheduleAdd:
		response.err = c.store.AddSchedule(req.item)
		if response.err == nil {
			c.schedule.Add(req.item)
			response.created = req.item
		}
	case scheduleDelete:
		response.err = c.store.DeleteSchedule(req.id)
		if response.err == nil {
			response.deleted = c.schedule.Delete(req.id)
		}
	case scheduleGet:
		response.items = c.schedule.Get()
	default:
		response.err = fmt.Errorf("unknown schedule operation: %d", req.operation)
	}
	req.response <- response
}

func (c *Core) popDueSchedules(now time.Time) []schedule.Item {
	items := c.schedule.PopDue(now)
	ready := items[:0]
	for _, item := range items {
		if err := c.store.DeleteSchedule(item.ID); err != nil {
			ylog.Error("Failed to delete schedule %s: %v", item.ID, err)
			c.schedule.Add(item)
			continue
		}
		ready = append(ready, item)
	}
	return ready
}
