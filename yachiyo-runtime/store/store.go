package store

import (
	"time"
	"uuid"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-runtime/schedule"
	"yachiyo/yachiyo-runtime/state"
)

type Checkpoint struct {
	SavedAt  time.Time
	State    state.Snapshot
	Sequence int64
}

type Restored struct {
	Events     []event.Event
	Checkpoint *Checkpoint
	Summary    *conversation.Summary
	Schedules  []schedule.Item
}

type Store interface {
	Load() (Restored, error)
	Append(e event.Event) error
	SaveCheckpoint(c Checkpoint) error
	SaveSummary(s conversation.Summary) error
	AddSchedule(item schedule.Item) error
	DeleteSchedule(id uuid.UUID) error
	Close() error
}
