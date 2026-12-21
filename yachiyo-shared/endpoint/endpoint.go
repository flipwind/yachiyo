package endpoint

import "yachiyo/yachiyo-shared/address"

type Endpoint struct {
	Name        string
	Description string //exhaustruct:optional
	ID          string
	Address     address.Address
	Capability  Capability
	Tools       []RemoteTool
}
