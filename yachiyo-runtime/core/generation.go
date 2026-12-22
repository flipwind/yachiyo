package core

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"uuid"
	"yachiyo/yachiyo-runtime/llm"
	"yachiyo/yachiyo-runtime/prompt"
	"yachiyo/yachiyo-runtime/state"
	"yachiyo/yachiyo-runtime/tool"
	"yachiyo/yachiyo-util/yerror"
)

const maxRetries = 3
const maxSteps = 10

type llmValue struct {
	Level string   `json:"level"`
	Value *float64 `json:"value"`
}

func (v llmValue) parse() (float64, error) {
	var inf, sup float64
	switch v.Level {
	case "slight":
		inf, sup = 0, 1.0/3
	case "moderate":
		inf, sup = 1.0/3, 2.0/3
	case "high":
		inf, sup = 2.0/3, 1
	default:
		return 0, fmt.Errorf("invalid level %q", v.Level)
	}

	if v.Value == nil {
		return 0, errors.New("missing value")
	}
	val := *v.Value
	if val < inf || val > sup {
		return 0, fmt.Errorf("value %v should be in [%v, %v] for %s", val, inf, sup, v.Level)
	}
	return val, nil
}

type llmOutput struct {
	Thoughts string `json:"thoughts"`
	Change   struct {
		AffectPress []struct {
			Emotion   string   `json:"emotion"`
			Intensity llmValue `json:"intensity"`
		} `json:"affect_press"`
		Concerns struct {
			Add []struct {
				Content   string   `json:"content"`
				Intensity llmValue `json:"intensity"`
				Memory    llmValue `json:"memory"`
			} `json:"add"`
			Update []struct {
				ID        *int      `json:"id"`
				Content   *string   `json:"content"`
				Intensity *llmValue `json:"intensity"`
				Recall    bool      `json:"recall"`
			} `json:"update"`
			Delete []*int `json:"delete"`
		} `json:"concerns"`
	} `json:"change"`
}

type output struct {
	Thoughts string
	Change   state.Change
}

func parseOutput(schema string, concerns []state.Concern) (output, error) {
	var llmoutput llmOutput

	if err := json.Unmarshal([]byte(schema), &llmoutput); err != nil {
		return output{}, fmt.Errorf("json unmarshal error: %w", err)
	}

	var change state.Change
	for _, affect := range llmoutput.Change.AffectPress {
		typ, ok := state.OCCEmotionMap[affect.Emotion]
		if !ok {
			return output{}, fmt.Errorf("affect emotion type invalid")
		}
		intensity, err := affect.Intensity.parse()
		if err != nil {
			return output{}, fmt.Errorf("affect intensity: %w", err)
		}
		change.Emotions = append(change.Emotions, state.OCCEmotion{Type: typ, Intensity: intensity})
	}

	for _, add := range llmoutput.Change.Concerns.Add {
		if strings.TrimSpace(add.Content) == "" {
			return output{}, errors.New("empty concern content")
		}
		intensity, err := add.Intensity.parse()
		if err != nil {
			return output{}, fmt.Errorf("concern intensity: %w", err)
		}
		memory, err := add.Memory.parse()
		if err != nil {
			return output{}, fmt.Errorf("concern memory: %w", err)
		}
		change.AddConcerns = append(change.AddConcerns, state.NewConcern(add.Content, intensity, memory))
	}

	used := make(map[int]bool)
	resolve := func(id *int) (uuid.UUID, error) {
		if id == nil || *id < 0 || *id >= len(concerns) {
			return uuid.Nil(), errors.New("invalid concern id")
		}
		if used[*id] {
			return uuid.Nil(), fmt.Errorf("duplicate concern id %d", *id)
		}
		used[*id] = true
		return concerns[*id].ID, nil
	}
	for _, update := range llmoutput.Change.Concerns.Update {
		id, err := resolve(update.ID)
		if err != nil {
			return output{}, err
		}
		if update.Content != nil && strings.TrimSpace(*update.Content) == "" {
			return output{}, errors.New("empty concern content")
		}
		item := state.ConcernUpdate{ID: id, Content: update.Content, Recall: update.Recall, Intensity: nil}
		if update.Intensity != nil {
			intensity, err := update.Intensity.parse()
			if err != nil {
				return output{}, fmt.Errorf("concern intensity: %w", err)
			}
			item.Intensity = &intensity
		}
		change.UpdateConcerns = append(change.UpdateConcerns, item)
	}
	for _, index := range llmoutput.Change.Concerns.Delete {
		id, err := resolve(index)
		if err != nil {
			return output{}, err
		}
		change.DeleteConcerns = append(change.DeleteConcerns, id)
	}

	ylog.Debug("Parsed LLM output schema: `%s`", schema)

	return output{Thoughts: llmoutput.Thoughts, Change: change}, nil
}

func generate(ctx context.Context, clients []llm.Client, messages []llm.Message, tools tool.Set, concerns []state.Concern) (output, error) {
	var lastErr error

	for index, client := range clients {
		if index != 0 {
			ylog.Info("Try using LLM #[%v] to generate.", index)
		}
		var retryNum = 0
		for step := 1; step <= maxSteps; step++ {
			if err := ctx.Err(); err != nil {
				return output{}, err
			}

			ylog.Info("LLM step %v: requesting model", step)
			if retryNum >= maxRetries {
				return output{}, fmt.Errorf("LLM failed after %v attempts: %w", maxRetries, errors.Join(yerror.ErrLLMGenerate, lastErr))
			}

			response, err := client.Generate(ctx, llm.Request{
				Messages: messages,
				JSON:     true,
				Tools:    tools.Specs(),
			})

			if err != nil {
				lastErr = err
				ylog.Error("LLM Generating error, retrying: %v", err)
				retryNum++
				continue
			}

			switch response.FinishReason {
			case llm.FinishStop:
				out, err := parseOutput(response.Content, concerns)
				if err != nil {
					messages = append(messages, prompt.JSONReminder())

					lastErr = fmt.Errorf("LLM output unusable: %w", err)
					retryNum++
					continue
				}
				ylog.Info("LLM finished after %v steps", step)
				// If successfully generated, return.
				return out, nil
			case llm.FinishToolCall:
				messages = append(messages, llm.Message{
					Role:      llm.RoleAssistant,
					Content:   response.Content,
					ToolCalls: response.ToolCalls,
				})

				for _, call := range response.ToolCalls {
					if ylog.DebugEnabled() {
						ylog.Debug("LLM using tool call: `%v`(%s), ID [%v]", call.Name, call.Arguments, call.ID)
					} else {
						ylog.Info("LLM using tool call: `%v`(%.500s), ID [%v]", call.Name, call.Arguments, call.ID)
					}
					out := tools.Call(call.Name, call.Arguments)

					if ylog.DebugEnabled() {
						ylog.Debug("LLM tool result: `%v` -> `%s`, ID [%v]", call.Name, out, call.ID)
					} else {
						ylog.Info("LLM tool result: `%v` -> `%.500s`, ID [%v]", call.Name, out, call.ID)
					}
					messages = append(messages, llm.Message{
						Role:       llm.RoleTool,
						Content:    out,
						ToolCallID: call.ID,
					})
				}
			case llm.FinishLength:
				return output{}, fmt.Errorf("model output exceeded limit: %w", yerror.ErrLLMGenerate)
			case llm.FinishContentFilter:
				return output{}, fmt.Errorf("output content is being filtered: %w", yerror.ErrLLMGenerate)
			case llm.FinishUnavailable:
				return output{}, fmt.Errorf("provider now unavailable: %w", yerror.ErrLLMGenerate)
			case llm.FinishAborted:
				return output{}, fmt.Errorf("output was aborted: %w", yerror.ErrLLMGenerate)
			default:
				lastErr = fmt.Errorf("unknown finish_reason: %v", response.FinishReason)
				ylog.Error("Unexcepted finish_reason, retrying: %v", response.FinishReason)
				retryNum++
				continue
			}
		}
		ylog.Error("LLM #[%v] exceeded %v steps, stop generating: %v", index, maxSteps, errors.Join(yerror.ErrLLMGenerate, lastErr))
	}

	return output{}, fmt.Errorf("Neither LLM successed, stop generating: %w", errors.Join(yerror.ErrLLMGenerate, lastErr))
}

func decide(ctx context.Context, clients []llm.DecisionClient, state, instruction string, threshold float64) (bool, error) {
	for index, client := range clients {
		if index != 0 {
			ylog.Info("Try using LLM #[%v] to decide.", index)
		}
		if err := ctx.Err(); err != nil {
			return false, err
		}
		ylog.Info("LLM deciding...")
		p, err := client.Noul(ctx, state, instruction)
		if err != nil {
			ylog.Error("LLM failed to decide: %v", err)
			continue
		}
		ylog.Info("Decision Model returns %v as its output.", p)
		return p > threshold, nil
	}

	return false, fmt.Errorf("Neither LLM successed, stop generating: %w", yerror.ErrLLMGenerate)
}
