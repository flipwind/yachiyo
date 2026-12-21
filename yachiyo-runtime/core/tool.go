package core

import (
	"cmp"
	"context"
	"encoding/json"
	"errors"
	"time"
	"uuid"
	"yachiyo/yachiyo-runtime/hub"
	"yachiyo/yachiyo-runtime/llm"
	"yachiyo/yachiyo-runtime/prompt"
	"yachiyo/yachiyo-runtime/schedule"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-runtime/tool"
	"yachiyo/yachiyo-shared/action"
	"yachiyo/yachiyo-shared/address"
	"yachiyo/yachiyo-shared/endpoint"
)

type scheduleRequester func(context.Context, scheduleRequest) scheduleResponse

func getBuildinTools(ctx context.Context, snap state.Snapshot, cause prompt.Cause, sent *[]sentMessage, hub hub.Hub, requestSchedule scheduleRequester) []tool.Tool {
	builtinTools := make([]tool.Tool, 0)

	test := tool.Tool{
		Spec: llm.ToolSpec{
			Description: "Return a fixed string",
			Name:        "get_a_string",
		},
		Execute: func(payload string) (string, error) {
			return "Hello yachiyo!", nil
		},
	}

	get_affect := tool.Tool{
		Spec: llm.ToolSpec{
			Description: "Return the Runtime Affect string",
			Name:        "get_runtime_affect",
		},
		Execute: func(payload string) (string, error) {
			return prompt.Affect(snap.Mood, snap.Emotions), nil
		},
	}

	availableAddr := tool.Tool{
		Spec: llm.ToolSpec{
			Description: "Query currently online addresses that support a given capability, like message.text",
			Name:        "available_address",
			Parameters: json.RawMessage(`{
				"type": "object",
				"properties": {
					"capability": {"type":"string", "description":"Capability name, now only message.text"}
				},
				"required": ["capability"]
			}`),
		},
		Execute: func(payload string) (string, error) {
			var args struct {
				Capability string `json:"capability"`
			}
			if err := json.Unmarshal([]byte(payload), &args); err != nil {
				return "", err
			}
			addrs, err := hub.AvailableAddresses(args.Capability)
			if err != nil {
				return "", err
			}

			li := make([]string, 0)
			if len(addrs) == 0 {
				return "no available address", nil
			}
			for _, a := range addrs {
				li = append(li, a.Content)
			}

			byt, _ := json.Marshal(li)
			return string(byt), nil
		},
	}

	commitMessage := tool.Tool{
		Spec: llm.ToolSpec{
			Name:        "commit_message",
			Description: "Send text messages to a target address.",
			Parameters: json.RawMessage(`{
				"type": "object",
				"properties": {
					"address":  {"type": "string", "description": "Target address which own ability message.text"},
					"messages": {"type": "array", "items": {"type": "string"}, "description": "List of message bubbles to send"}
				},
				"required": ["address", "messages"]
			}`),
		},
		Execute: func(payload string) (string, error) {
			var args struct {
				Address  string   `json:"address"`
				Messages []string `json:"messages"`
			}
			if err := json.Unmarshal([]byte(payload), &args); err != nil {
				return "", err
			}

			if len(args.Messages) == 0 {
				return "", errors.New("messages cannot be empty")
			}

			now := time.Now()
			addr := address.New(args.Address)
			err := hub.SendMessage(action.AssistantMessage{
				Address:    addr,
				Content:    args.Messages,
				Timestamp:  now,
				Initiative: cause == prompt.Initiative,
			})

			if err != nil {
				return "", err
			}

			*sent = append(*sent, sentMessage{
				Address:   addr,
				Content:   args.Messages,
				Timestamp: now,
			})

			return "Message sent successfully.", nil
		},
	}

	scheduleAddTool := tool.Tool{
		Spec: llm.ToolSpec{
			Name:        "schedule_add",
			Description: "Create a one-time scheduled appointment. Address is optional. If omitted, decide the target address when the appointment fires.",
			Parameters:  json.RawMessage(`{"type":"object","properties":{"due_at":{"type":"string","description":"Due time in RFC3339 format"},"content":{"type":"string"},"address":{"type":"string"}},"required":["due_at","content"]}`),
		},
		Execute: func(payload string) (string, error) {
			var args struct {
				DueAt   time.Time `json:"due_at"`
				Content string    `json:"content"`
				Address string    `json:"address"`
			}
			if err := json.Unmarshal([]byte(payload), &args); err != nil {
				return "", err
			}
			if args.DueAt.IsZero() || args.Content == "" {
				return "", errors.New("due_at and content are required")
			}
			item := schedule.Item{ID: uuid.NewV7(), Address: address.New(args.Address), Content: args.Content, DueAt: args.DueAt}
			response := requestSchedule(ctx, scheduleRequest{operation: scheduleAdd, item: item, response: make(chan scheduleResponse, 1)})
			if response.err != nil {
				return "", response.err
			}
			return response.created.ID.String(), nil
		},
	}

	scheduleDeleteTool := tool.Tool{
		Spec: llm.ToolSpec{Name: "schedule_delete", Description: "Delete a scheduled appointment by ID.", Parameters: json.RawMessage(`{"type":"object","properties":{"id":{"type":"string"}},"required":["id"]}`)},
		Execute: func(payload string) (string, error) {
			var args struct {
				ID string `json:"id"`
			}
			if err := json.Unmarshal([]byte(payload), &args); err != nil {
				return "", err
			}
			id, err := uuid.Parse(args.ID)
			if err != nil {
				return "", err
			}
			response := requestSchedule(ctx, scheduleRequest{operation: scheduleDelete, id: id, response: make(chan scheduleResponse, 1)})
			if response.err != nil {
				return "", response.err
			}
			if !response.deleted {
				return "appointment not found", nil
			}
			return "appointment deleted", nil
		},
	}

	scheduleGetTool := tool.Tool{
		Spec: llm.ToolSpec{Name: "schedule_get", Description: "List all scheduled appointments.", Parameters: json.RawMessage(`{"type":"object","properties":{}}`)},
		Execute: func(payload string) (string, error) {
			response := requestSchedule(ctx, scheduleRequest{operation: scheduleGet, response: make(chan scheduleResponse, 1)})
			if response.err != nil {
				return "", response.err
			}
			type appointment struct {
				ID      string `json:"id"`
				Address string `json:"address"`
				Content string `json:"content"`
				DueAt   string `json:"due_at"`
			}
			items := make([]appointment, 0, len(response.items))
			for _, item := range response.items {
				items = append(items, appointment{
					ID:      item.ID.String(),
					Address: cmp.Or(item.Address.Content, "not set"),
					Content: item.Content,
					DueAt:   item.DueAt.Format(time.RFC3339),
				})
			}
			data, err := json.Marshal(items)
			return string(data), err
		},
	}

	builtinTools = append(builtinTools, test, get_affect, availableAddr, commitMessage, scheduleAddTool, scheduleDeleteTool, scheduleGetTool)

	return builtinTools
}

func getTools(ctx context.Context, snap state.Snapshot, cause prompt.Cause, sent *[]sentMessage, hub hub.Hub, requestSchedule scheduleRequester, clients []endpoint.Endpoint) []tool.Tool {
	tools := make([]tool.Tool, 0)

	builtinTools := getBuildinTools(ctx, snap, cause, sent, hub, requestSchedule)
	tools = append(tools, builtinTools...)
	for _, client := range clients {
		for _, t := range client.Tools {
			tools = append(tools, tool.Tool{
				Spec: llm.ToolSpec{
					Name:        t.Name,
					Description: t.Description,
					Parameters:  t.Parameters,
				},
				Execute: func(payload string) (string, error) {
					reqID := uuid.NewV7()
					return hub.UseTool(ctx, t.Address, reqID.String(), t.Name, payload)
				},
			})
		}
	}

	return tools
}
