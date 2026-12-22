package prompt

import (
	"fmt"
	"strings"
	"time"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-runtime/llm"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-shared/address"
	"yachiyo/yachiyo-shared/endpoint"
	"yachiyo/yachiyo-shared/trigger"
)

const timeLayout = "2006.01.02 15:04:05"

func userMessage(author, platform, content string, address address.Address, t time.Time) string {
	// e.g. <Iroha>(2030.07.21 16:16:08/Client) Good evening Yachiyo~
	return fmt.Sprintf("<%s>(%s/%s, %s) %s", author, t.Format(timeLayout), platform, address.Content, content)
}

func RenderUserMessage(m trigger.UserMessage) string {
	return userMessage(m.Author, m.Platform, m.Content, m.Address, m.Timestamp)
}

func groupMessage(m trigger.GroupRecentMessage, nickname string) string {
	author := m.Author
	if m.Self {
		author = nickname + " (assistant)"
	}
	return fmt.Sprintf("[%s] %s: %s", m.Timestamp.Format(timeLayout), author, m.Message)
}

func groupContext(cur trigger.UserMessage, nickname string) string {
	b := "Recent messages in this group before current message:\n"
	for _, msg := range cur.GroupRecentMessages {
		b += groupMessage(msg, nickname) + "\n"
	}
	return b + "\nCurrent group message: " + RenderUserMessage(cur)
}

func Clients(clients []endpoint.Endpoint) string {
	if len(clients) == 0 {
		return "None"
	}
	lines := make([]string, 0, len(clients))
	for _, client := range clients {
		description := "client not provided"
		if client.Description != "" {
			description = client.Description
		}
		lines = append(lines, fmt.Sprintf(`Client: [%s]
Root Address: %s
Description: %q`,
			client.Name, client.Address.Content, description))
	}
	return strings.Join(lines, "\n")
}

func Affect(cur state.PAD, emotion []state.OCCEmotion) string {
	moods := ""
	for _, mood := range emotion {
		moods += fmt.Sprintf("	- %s: %f\n", mood.Type.Name, mood.Intensity)
	}

	if moods == "" {
		moods = "	- Normal"
	}

	return fmt.Sprintf(`Mood Octants: %s
PAD Space: %s
Active Moods:
%s`, cur.Category(), cur.String(), moods)
}

func Concerns(concerns []state.Concern) string {
	cs := ""
	for index, c := range concerns {
		cs += fmt.Sprintf("{index: %d} [Created at %s; Intensity: %.2f; Memory: %.2f] %q\n",
			index, c.CreateAt.Format(timeLayout), c.Intensity, c.Memory, c.Content)
	}
	return cs
}

func UserMessage(m event.UserMessage) string {
	return userMessage(m.Author, m.Platform, m.Content, m.Address, m.Timestamp)
}

func AssistantMessage(m event.AssistantMessage, nickname string) string {
	// e.g. <Yachiyo>(2030.07.21 16:16:09 -> wsjson://testclient/private/1, passive) `Iroha!` `Suki~`
	mode := "passive"
	if m.Initiative {
		mode = "initiative"
	}
	target := ""
	if m.Address.Content != "" {
		target = " -> " + m.Address.Content
	}

	msg := fmt.Sprintf("<%s>(%s%s, %s)", nickname, m.Timestamp.Format(timeLayout), target, mode)
	for _, message := range m.Content {
		msg += fmt.Sprintf(" `%s`", message)
	}
	return msg
}

func Event(e event.Event, nickname string) string {
	switch m := e.(type) {
	case event.UserMessage:
		return UserMessage(m)
	case event.AssistantMessage:
		return AssistantMessage(m, nickname)
	default:
		ylog.Error("Unknown event: %T", m)
		return ""
	}
}

func Summary(s conversation.Summary) string {
	return fmt.Sprintf(`<CompressNode>[Compressed at %s]
%s`, s.CreateAt.Format(timeLayout), s.Content)
}

func JSONReminder() llm.Message {
	return llm.Message{
		Role:    llm.RoleUser,
		Content: "<PROCESS HINT> JSON MODE IS ENABLED. YOU MUST FOLLOW THE JSON OUTPUT RULE.",
	}
}
