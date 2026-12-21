package trigger

import (
	"time"
	"yachiyo/yachiyo-shared/address"
)

type Trigger interface {
	trigger()
}

type UserMessage struct {
	Author    string
	Platform  string
	Content   string
	Timestamp time.Time
	Address   address.Address

	IsGroup              bool //exhaustruct:optional
	IsGroupDirectRelated bool //exhaustruct:optional

	GroupRecentMessages []GroupRecentMessage //exhaustruct:optional
}

type GroupRecentMessage struct {
	Message   string
	Timestamp time.Time
	Author    string
	Self      bool //exhaustruct:optional
}

func (*UserMessage) trigger() {}

type MessageHistoryRequest struct {
	Address address.Address
}

func (*MessageHistoryRequest) trigger() {}

type RuntimeStateRequest struct {
	Address address.Address
}

func (*RuntimeStateRequest) trigger() {}
