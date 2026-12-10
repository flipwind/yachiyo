package decider

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
	"yachiyo/yachiyo-runtime/llm"
)

const decisionQuestionID = "decision"

type TypeSafeProvider struct {
	client   http.Client
	endpoint string
	apiKey   string
	model    string
}

var _ llm.DecisionClient = (*TypeSafeProvider)(nil)

// NewTypeSafeProvider takes the full URL of the System One endpoint.
func NewTypeSafeProvider(endpoint, apiKey, model string) *TypeSafeProvider {
	return &TypeSafeProvider{
		client: http.Client{
			Timeout: 10 * time.Second,
			// Keep the request body and API key at the configured endpoint.
			CheckRedirect: func(*http.Request, []*http.Request) error {
				return http.ErrUseLastResponse
			},
		},
		endpoint: endpoint,
		apiKey:   apiKey,
		model:    model,
	}
}

func (p *TypeSafeProvider) Noul(ctx context.Context, state, instructions string) (float64, error) {
	if strings.TrimSpace(instructions) == "" {
		return 0, fmt.Errorf("typesafe: noul question is empty")
	}

	type question struct {
		Type         string `json:"type"`
		Instructions string `json:"instructions"`
	}
	body, err := json.Marshal(struct {
		Model     string              `json:"model"`
		State     string              `json:"state"`
		Questions map[string]question `json:"questions"`
	}{
		Model: p.model,
		State: state,
		Questions: map[string]question{
			decisionQuestionID: {Type: "noul", Instructions: instructions},
		},
	})
	if err != nil {
		return 0, fmt.Errorf("typesafe: encode request: %w", err)
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, p.endpoint, bytes.NewReader(body))
	if err != nil {
		return 0, fmt.Errorf("typesafe: create request: %w", err)
	}
	req.Header.Set("Authorization", "Bearer "+p.apiKey)
	req.Header.Set("Content-Type", "application/json")

	resp, err := p.client.Do(req)
	if err != nil {
		return 0, fmt.Errorf("typesafe: send request: %w", err)
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return 0, fmt.Errorf("typesafe: unexpected HTTP status %d", resp.StatusCode)
	}

	const maxResponseBytes = 1 << 20
	responseBody, err := io.ReadAll(io.LimitReader(resp.Body, maxResponseBytes+1))
	if err != nil {
		return 0, fmt.Errorf("typesafe: read response: %w", err)
	}
	if len(responseBody) > maxResponseBytes {
		return 0, fmt.Errorf("typesafe: response exceeds %d bytes", maxResponseBytes)
	}

	var result struct {
		Answers map[string]struct {
			Type string   `json:"type"`
			Noul *float64 `json:"noul"`
		} `json:"answers"`
	}
	if err := json.Unmarshal(responseBody, &result); err != nil {
		return 0, fmt.Errorf("typesafe: decode response: %w", err)
	}
	answer := result.Answers[decisionQuestionID]
	if answer.Type != "noul" || answer.Noul == nil || *answer.Noul < 0 || *answer.Noul > 1 {
		return 0, fmt.Errorf("typesafe: missing or invalid noul answer")
	}
	return *answer.Noul, nil
}
