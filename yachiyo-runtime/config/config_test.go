package config

import (
	"errors"
	"strings"
	"testing"
	"yachiyo/yachiyo-util/yerror"
)

var example = `
nickname: Yachiyo

log:
  level: debug

core:
  bigfive:
    openness: 0.92
    conscientiousness:  0.65
    extraversion: 0.88
    agreeableness: 0.82
    neuroticism: 0.42

prompt:
  system: ./prompt/system.md
  compress: ./prompt/compress.md

gateway:
  wsjson:
    enabled: True
    port: 16899

initiative:
  energy: 
    curve: (1+cos(π/12*(x-14)))/2
  threshold: 0.9
  factors:
    sociability: 
      curve:  0.8
      value:  0.8
      max:    1
      weight: 1
    alonetime:
      curve:  1/(1+e^((-0.1)*x+3))
      value:  0
      max:    1
      weight: 5
    daytime:
      curve:  sin((π/12)*(x+14))+0.5
      value:  0
      max:    1.5
      weight: 2

llm:
  default: deepseek
  providers:
    - enabled: True
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
      
    - enabled: True
      name: qwen3.7-plus
      base_url: <your-base-url-here>
      secret: <your-key-here>
      model: qwen3.7-plus
`

func TestConfigParse(t *testing.T) {
	cfg, warns, err := Parse([]byte(example))
	if len(warns) != 0 {
		t.Fatal(warns)
	}
	if err != nil {
		t.Fatal(err)
	}

	if cfg.LLM.Default != "deepseek" {
		t.Fatalf("expected default provider deepseek, got %q", cfg.LLM.Default)
	}
	if len(cfg.LLM.Providers) != 2 {
		t.Fatalf("expected 2 providers, got %d", len(cfg.LLM.Providers))
	}

	ds, ok := cfg.LLM.Providers["deepseek"]
	if !ok || !ds.Enabled || ds.Model != "deepseek-v4-pro" || ds.BaseURL != "https://api.deepseek.com" {
		t.Fatalf("unexpected deepseek provider: %+v", ds)
	}

	qwen, ok := cfg.LLM.Providers["qwen3.7-plus"]
	if !ok || !qwen.Enabled || qwen.Model != "qwen3.7-plus" {
		t.Fatalf("unexpected qwen provider: %+v", qwen)
	}
}

func TestConfigParseLLMValidation(t *testing.T) {
	base := example[:strings.Index(example, "llm:")]

	tests := []struct {
		name         string
		llmYAML      string
		wantErrIs    error                     //exhaustruct:optional
		wantErrSub   string                    //exhaustruct:optional
		check        func(t *testing.T, cfg Config) //exhaustruct:optional
	}{
		{
			name: "loads enabled and disabled providers",
			llmYAML: `llm:
  default: deepseek
  providers:
    - enabled: true
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
    - enabled: false
      name: backup
      base_url: https://api.backup.example
      secret: <your-key-here>
      model: model
`,
			check: func(t *testing.T, cfg Config) {
				if cfg.LLM.Default != "deepseek" {
					t.Fatalf("expected default deepseek, got %q", cfg.LLM.Default)
				}
				if len(cfg.LLM.Providers) != 2 {
					t.Fatalf("expected 2 providers, got %d", len(cfg.LLM.Providers))
				}
				if cfg.LLM.Providers["backup"].Enabled {
					t.Fatalf("expected backup provider to be disabled")
				}
			},
		},
		{
			name: "rejects duplicate provider name",
			llmYAML: `llm:
  default: deepseek
  providers:
    - enabled: true
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
    - enabled: true
      name: deepseek
      base_url: https://api.other.example
      secret: <your-key-here>
      model: other-model
`,
			wantErrIs: yerror.ErrFieldInvalid,
		},
		{
			name: "rejects empty provider name",
			llmYAML: `llm:
  default: deepseek
  providers:
    - enabled: true
      name: "   "
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
`,
			wantErrIs: yerror.ErrFieldInvalid,
		},
		{
			name: "rejects disabled default provider",
			llmYAML: `llm:
  default: deepseek
  providers:
    - enabled: false
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
`,
			wantErrSub: "No available default provider is provided",
		},
		{
			name: "rejects missing default provider with both errors",
			llmYAML: `llm:
  providers:
    - enabled: true
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
`,
			wantErrIs:  yerror.ErrFieldRequired,
			wantErrSub: "No available default provider is provided",
		},
		{
			name: "rejects incomplete non-default provider",
			llmYAML: `llm:
  default: deepseek
  providers:
    - enabled: true
      name: deepseek
      base_url: https://api.deepseek.com
      secret: <your-key-here>
      model: deepseek-v4-pro
    - enabled: true
      name: broken
      base_url: https://api.broken.example
      model: broken-model
`,
			wantErrIs: yerror.ErrFieldIncomplete,
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			cfg, _, err := Parse([]byte(base + tc.llmYAML))
			if tc.wantErrIs != nil || tc.wantErrSub != "" {
				if err == nil {
					t.Fatalf("expected error, got nil")
				}
				if tc.wantErrIs != nil && !errors.Is(err, tc.wantErrIs) {
					t.Fatalf("expected error %v, got %v", tc.wantErrIs, err)
				}
				if tc.wantErrSub != "" && !strings.Contains(err.Error(), tc.wantErrSub) {
					t.Fatalf("expected error containing %q, got %v", tc.wantErrSub, err)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if tc.check != nil {
				tc.check(t, cfg)
			}
		})
	}
}