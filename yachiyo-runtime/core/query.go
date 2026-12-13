package core

import (
	"time"
	"yachiyo/yachiyo-runtime/event"
	"yachiyo/yachiyo-shared/action"
	"yachiyo/yachiyo-shared/trigger"
)

func (c *Core) processRuntimeStateRequest(t trigger.RuntimeStateRequest) action.Action {
	actives := make([]action.OCCEmotion, 0)
	snap := c.state.Snapshot()
	for _, emo := range snap.Emotions {
		actives = append(actives, action.OCCEmotion{
			Type:      emo.Type.Name,
			Intensity: emo.Intensity,
		})
	}

	concerns := make([]action.Concern, 0)
	for _, item := range snap.Concerns {
		concerns = append(concerns, action.Concern{
			CreateAt:  item.CreateAt.Unix(),
			Intensity: item.Intensity,
			Memory:    item.Memory,
			Content:   item.Content,
		})
	}

	return &action.RuntimeState{
		Timetick: time.Now().Unix(),
		Energy:   snap.Energy,
		Affect: action.Affect{
			Octants:   snap.Mood.Octants(),
			Pleasure:  snap.Mood.Pleasure(),
			Arousal:   snap.Mood.Arousal(),
			Dominance: snap.Mood.Dominance(),
			Actives:   actives,
		},
		Concerns: concerns,
		Address:  t.Address,
	}
}

func (c *Core) processMessageHistoryRequest(t trigger.MessageHistoryRequest) action.Action {
	hist := c.conv.Events()
	msgs := make([]action.HistoryMessage, 0)

	for _, h := range hist {
		switch m := h.(type) {
		case event.AssistantMessage:
			if m.Address != t.Address {
				break
			}

			msgs = append(msgs, &action.AssistantHistoryMessage{
				Content:    m.Content,
				Timestamp:  m.Timestamp,
				Initiative: m.Initiative,
			})
		case event.UserMessage:
			if m.Address != t.Address {
				break
			}

			msgs = append(msgs, &action.UserHistoryMessage{
				Content:   m.Content,
				Timestamp: m.Timestamp,
			})
		}
	}

	return &action.MessageHistory{
		Messages: msgs,
		Address:  t.Address,
	}
}
