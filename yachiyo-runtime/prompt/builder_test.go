package prompt

import (
	"strings"
	"testing"
	"time"
	"yachiyo/yachiyo-runtime/conversation"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-runtime/llm"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-shared/address"
	"yachiyo/yachiyo-shared/trigger"
)

func lastNonSystemRole(msgs []llm.Message) llm.Role {
	for i := len(msgs) - 1; i >= 0; i-- {
		if msgs[i].Role != llm.RoleSystem {
			return msgs[i].Role
		}
	}
	return ""
}

func TestStatementPromptTime(t *testing.T) {
	now := time.Date(2026, 12, 16, 0, 5, 0, 0, time.FixedZone("UTC+8", 8*60*60))
	snap := state.Snapshot{LastActive: now.Add(-15 * time.Minute).UTC()}
	got := statementPrompt(snap, nil, now)
	for _, want := range []string{
		"Current Time: 2026.12.16 00:05:00 Wednesday UTC+08:00",
		"Last Active Time: 2026.12.15 23:50:00",
		"Time Since Last Activity: 15m0s",
	} {
		if !strings.Contains(got, want) {
			t.Errorf("missing %q in %s", want, got)
		}
	}
}

func TestBuild_Passive(t *testing.T) {
	now := time.Date(2030, 7, 21, 16, 16, 8, 0, time.UTC)
	cur := trigger.UserMessage{
		Timestamp: now, Author: "Iroha", Platform: "Client",
		Address: address.New("wsjson://client/1"), Content: "hello",
	}
	msgs := Build(Input{
		Trigger:      PassiveTrigger(cur, "Yachiyo"),
		Nickname:     "Yachiyo",
		SystemPrompt: "persona",
		State:        state.Snapshot{LastActive: now},
	})

	if len(msgs) != 3 {
		t.Fatalf("len(msgs) = %d, want 3", len(msgs))
	}
	if msgs[0].Role != llm.RoleSystem || msgs[1].Role != llm.RoleSystem || msgs[2].Role != llm.RoleUser {
		t.Errorf("unexpected roles: %q, %q, %q", msgs[0].Role, msgs[1].Role, msgs[2].Role)
	}
	if msgs[2].Content != RenderUserMessage(cur) {
		t.Errorf("unexpected passive trigger: %s", msgs[2].Content)
	}
}

func TestPassiveGroupContext(t *testing.T) {
	cur := trigger.UserMessage{
		IsGroup: true, Author: "Iroha", Content: "明天吧",
		GroupRecentMessages: []trigger.GroupRecentMessage{
			{Author: "Alice", Message: "一起去吗？"},
			{Self: true, Author: "bot", Message: "什么时候？"},
		},
	}
	got := PassiveTrigger(cur, "Yachiyo").Content
	decision, _ := BuildDecision(state.Snapshot{}, cur, "Yachiyo", nil)
	if !strings.Contains(got, "Alice: 一起去吗？") || !strings.Contains(got, "Yachiyo (assistant): 什么时候？") ||
		!strings.HasSuffix(got, RenderUserMessage(cur)) || !strings.HasSuffix(decision, got+"\n") {
		t.Errorf("unexpected group context: %s", got)
	}
}

func TestBuild_InitiativeEndsWithUser(t *testing.T) {
	now := time.Date(2030, 7, 21, 16, 16, 8, 0, time.UTC)
	msgs := Build(Input{
		Trigger:      InitiativeTrigger(),
		Nickname:     "Yachiyo",
		SystemPrompt: "persona",
		Window: conversation.Window{
			Events: []event.Event{
				event.UserMessage{
					Meta:     event.Meta{Timestamp: now},
					Author:   "Iroha",
					Platform: "Client",
					Content:  "good night",
				},
				event.AssistantMessage{
					Meta:    event.Meta{Timestamp: now.Add(time.Second)},
					Content: []string{"good night~"},
				},
			},
		},
		State: state.Snapshot{LastActive: now},
	})

	if len(msgs) != 5 {
		t.Fatalf("len(msgs) = %d, want 5", len(msgs))
	}
	if got := lastNonSystemRole(msgs); got != llm.RoleUser {
		t.Errorf("last non-system role = %q, want %q", got, llm.RoleUser)
	}
	if msgs[len(msgs)-1].Role != llm.RoleUser {
		t.Errorf("last message role = %q, want %q", msgs[len(msgs)-1].Role, llm.RoleUser)
	}
}

func TestBuildCompression_AssistantEndingHistory(t *testing.T) {
	now := time.Date(2030, 7, 21, 16, 16, 8, 0, time.UTC)
	summary := conversation.Summary{
		CreateAt: now,
		Content:  "# 长期信息\n旧摘要",
	}
	msgs := BuildCompression(conversation.Window{
		Summary: &summary,
		Events: []event.Event{
			event.UserMessage{
				Meta:     event.Meta{Timestamp: now},
				Author:   "Iroha",
				Platform: "Client",
				Content:  "hi",
			},
			event.AssistantMessage{
				Meta:    event.Meta{Timestamp: now.Add(time.Second)},
				Content: []string{"hello!"},
			},
		},
	}, "compress rules", "Yachiyo")

	if len(msgs) != 5 {
		t.Fatalf("len(msgs) = %d, want 5", len(msgs))
	}
	if msgs[len(msgs)-2].Role != llm.RoleSystem || msgs[len(msgs)-2].Content != "compress rules" {
		t.Errorf("second-to-last message = %+v, want system compress rules", msgs[len(msgs)-2])
	}
	if msgs[len(msgs)-1].Role != llm.RoleUser {
		t.Errorf("last message role = %q, want %q", msgs[len(msgs)-1].Role, llm.RoleUser)
	}
	if got := lastNonSystemRole(msgs); got != llm.RoleUser {
		t.Errorf("last non-system role = %q, want %q", got, llm.RoleUser)
	}
}

func TestJSONReminder_IsUserRole(t *testing.T) {
	msg := JSONReminder()
	if msg.Role != llm.RoleUser {
		t.Errorf("JSONReminder().Role = %q, want %q", msg.Role, llm.RoleUser)
	}
}
