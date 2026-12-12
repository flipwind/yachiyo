package state

import (
	"fmt"
	"slices"
	"time"
)

type State struct {
	energy     Energy
	affect     Engine
	lastActive time.Time
}

type Snapshot struct {
	Energy     float64
	LastActive time.Time

	DefaultMood PAD
	Mood        PAD
	Emotions    []OCCEmotion
}

// Change represents a change applied to State.
type Change struct {
	Emotions []OCCEmotion
}

func Initial(personality BigFive, now time.Time) Snapshot {
	affect := NewEngine(personality, nil, nil)
	return Snapshot{
		Energy:      0,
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
		affect:     affect,
		lastActive: snap.LastActive,
	}
}

func (s *State) Snapshot() Snapshot {
	return Snapshot{
		Energy:      s.energy.Value(),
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

	return nil
}

func (s *State) Touch(now time.Time) {
	s.lastActive = now
}

func (s *State) Apply(c Change) {
	for _, affect := range c.Emotions {
		s.affect.Press(affect)
	}
}
