package state

import (
	"math"
	"time"
	"uuid"
)

type Concern struct {
	ID       uuid.UUID
	CreateAt time.Time

	Content   string
	Intensity float64 // how do you care it
	Memory    float64 // how huge the impression does it give to you
}

type ConcernUpdate struct {
	ID        uuid.UUID
	Content   *string
	Intensity *float64
	Recall    bool
}

func NewConcern(content string, intensity float64, memory float64) Concern {
	return Concern{
		ID:       uuid.NewV7(),
		CreateAt: time.Now(),

		Content:   content,
		Intensity: intensity,
		Memory:    memory,
	}
}

func (c *Concern) Decay(d time.Duration) {
	const decayTau float64 = 24 * 60 * 60

	if d > 0 {
		c.Memory *= math.Exp(-d.Seconds() / decayTau)
	}
}
