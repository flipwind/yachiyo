package state

import (
	"fmt"
	"slices"
	"time"
	"uuid"
)

type State struct {
	energy     Energy
	affect     Engine
	concerns   []Concern
	lastActive time.Time
}

type Snapshot struct {
	Energy     float64
	Concerns   []Concern
	LastActive time.Time

	DefaultMood PAD
	Mood        PAD
	Emotions    []OCCEmotion
}

// Change represents a change applied to State.
type Change struct {
	Emotions       []OCCEmotion
	AddConcerns    []Concern
	UpdateConcerns []ConcernUpdate
	DeleteConcerns []uuid.UUID
}

func Initial(personality BigFive, now time.Time) Snapshot {
	affect := NewEngine(personality, nil, nil)
	return Snapshot{
		Energy:      0,
		Concerns:    make([]Concern, 0),
		LastActive:  now,
		DefaultMood: affect.Default,
		Mood:        affect.Current.Position,
		Emotions:    affect.Emotions,
	}
}

func Restore(personality BigFive, energy Energy, snap Snapshot) *State {
	emotion := slices.Clone(snap.Emotions)
	affect := NewEngine(personality, &snap.Mood, &emotion)

	return &State{
		energy:     energy,
		concerns:   slices.Clone(snap.Concerns),
		affect:     affect,
		lastActive: snap.LastActive,
	}
}

func (s *State) Snapshot() Snapshot {
	return Snapshot{
		Energy:      s.energy.Value(),
		Concerns:    slices.Clone(s.concerns),
		LastActive:  s.lastActive,
		DefaultMood: s.affect.Default,
		Mood:        s.affect.Current.Position,
		Emotions:    slices.Clone(s.affect.Emotions),
	}
}

func (s *State) Advance(d time.Duration, now time.Time) error {
	// Affect Engine
	s.affect.Simulate(d.Seconds(), s.affect.Default)

	// Initiative
	if err := s.energy.Update(now); err != nil {
		return fmt.Errorf("energy updated error: %w", err)
	}

	// Concerns
	const boundary = 2e-2

	concerns := make([]Concern, 0, len(s.concerns))
	for _, c := range s.concerns {
		c.Decay(d)

		if c.Memory >= boundary {
			concerns = append(concerns, c)
		}
	}

	s.concerns = concerns

	return nil
}

func (s *State) Touch(now time.Time) {
	s.lastActive = now
}

func (s *State) Apply(c Change) {
	for _, affect := range c.Emotions {
		s.affect.Press(affect)
	}

	for _, update := range c.UpdateConcerns {
		for i := range s.concerns {
			item := &s.concerns[i]
			if item.ID != update.ID {
				continue
			}
			if update.Content != nil {
				item.Content = *update.Content
			}
			if update.Intensity != nil {
				item.Intensity = *update.Intensity
			}
			if update.Recall {
				item.Memory = min(1, item.Memory+0.3)
			}
			break
		}
	}
	s.concerns = slices.DeleteFunc(s.concerns, func(item Concern) bool {
		return slices.Contains(c.DeleteConcerns, item.ID)
	})
	s.concerns = append(s.concerns, c.AddConcerns...)
}
