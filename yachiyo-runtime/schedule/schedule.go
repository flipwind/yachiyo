package schedule

import (
	"slices"
	"strings"
	"time"
	"uuid"
	"yachiyo/yachiyo-shared/address"
)

type Item struct {
	ID      uuid.UUID
	Address address.Address
	Content string
	DueAt   time.Time
}

func itemSort(a, b Item) int {
	if d := a.DueAt.Compare(b.DueAt); d != 0 {
		return d
	}
	return strings.Compare(a.ID.String(), b.ID.String())
}

// Returns a copy of sorted Item List.
func itemsSort(items []Item) []Item {
	s := slices.Clone(items)
	slices.SortFunc(s, itemSort)
	return s
}

type Schedule struct{ items []Item }

func New(items []Item) Schedule { return Schedule{items: slices.Clone(items)} }

func (s *Schedule) Add(item Item) { s.items = append(s.items, item) }

func (s *Schedule) Delete(id uuid.UUID) bool {
	for i, item := range s.items {
		if item.ID == id {
			s.items = append(s.items[:i], s.items[i+1:]...)
			return true
		}
	}
	return false
}

func (s Schedule) Get() []Item {
	return itemsSort(s.items)
}

func (s *Schedule) PopDue(now time.Time) []Item {
	due := make([]Item, 0)
	remaining := make([]Item, 0)

	for _, item := range s.items {
		if !item.DueAt.After(now) {
			due = append(due, item)
		} else {
			remaining = append(remaining, item)
		}
	}

	s.items = remaining
	return itemsSort(due)
}
