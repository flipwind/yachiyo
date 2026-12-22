package config

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"
	"yachiyo/yachiyo-util/yerror"
	"yachiyo/yachiyo-util/ywarning"
)

const exampleConfig = `nickname: Test-Yachiyo
decision:
  threshold: 0.8
  aliases: ["八千代", "Yachi"]
log:
  level: DeBuG
core:
  bigfive:
    openness: 0
    conscientiousness: 0.6
    extraversion: 1
    agreeableness: 0.8
    neuroticism: 0.4
prompt:
  system: ./prompt/system.md
  compress: ./prompt/compress.md
gateway:
  wsjson:
    enabled: true
    port: 16899
initiative:
  energy:
    curve: (1+cos(π/12*(x-14)))/2
  threshold: 0.75
`

const exampleRoles = `llm:
  roles:
    chat: [backup, " qwen ", unknown, deepseek]
    decision: [unknown, " deepseek ", backup, qwen]
`

const exampleProviders = `  providers:
    - enabled: true
      name: " deepseek "
      base_url: https://deepseek.example
      secret: deepseek-test-key
      model: deepseek-test-model
      decision: true
    - enabled: true
      name: qwen
      base_url: https://qwen.example
      secret: qwen-test-key
      model: qwen-test-model
      decision: true
    - enabled: false
      name: backup
      base_url: https://backup.example
      secret: backup-test-key
      model: backup-test-model
`

const example = exampleConfig + exampleRoles + exampleProviders

func TestConfigParse(t *testing.T) {
	got, warns, err := Parse([]byte(example))
	if err != nil || len(warns) != 0 {
		t.Fatalf("Parse() returned warnings %v and error %v", warns, err)
	}

	deepseek := LLMProvider{Enabled: true, Name: "deepseek", BaseURL: "https://deepseek.example", Secret: "deepseek-test-key", Model: "deepseek-test-model", Decision: true}
	qwen := LLMProvider{Enabled: true, Name: "qwen", BaseURL: "https://qwen.example", Secret: "qwen-test-key", Model: "qwen-test-model", Decision: true}
	backup := LLMProvider{Enabled: false, Name: "backup", BaseURL: "https://backup.example", Secret: "backup-test-key", Model: "backup-test-model"}
	want := Config{
		Nickname:   "Test-Yachiyo",
		Decision:   Decision{Threshold: 0.8, Aliases: []string{"八千代", "Yachi"}},
		LogLevel:   LogDebug,
		BigFive:    BigFive{Openness: 0, Conscientiousness: 0.6, Extraversion: 1, Agreeableness: 0.8, Neuroticism: 0.4},
		Prompt:     Prompt{System: "./prompt/system.md", Compress: "./prompt/compress.md"},
		Gateways:   Gateways{Wsjson: Gateway{Enabled: true, Port: 16899}},
		Initiative: Initiative{Threshold: 0.75, EnergyCurve: "(1+cos(π/12*(x-14)))/2"},
		LLM: LLM{
			Role:      LLMRole{Chat: []LLMProvider{qwen, deepseek}, Decision: []LLMProvider{deepseek, qwen}},
			Providers: map[string]LLMProvider{"deepseek": deepseek, "qwen": qwen, "backup": backup},
		},
	}
	if !reflect.DeepEqual(got, want) {
		t.Errorf("Parse() = %+v, want %+v", got, want)
	}
}

func TestConfigParseDefaults(t *testing.T) {
	minimal := `prompt: {system: system.md, compress: compress.md}
gateway:
  wsjson: {enabled: false, port: 16899}
initiative:
  energy: {curve: x}
`

	got, warns, err := Parse([]byte(minimal + exampleRoles + exampleProviders))
	if err != nil {
		t.Fatal(err)
	}
	wantBigFive := BigFive{Openness: 0.92, Conscientiousness: 0.65, Extraversion: 0.88, Agreeableness: 0.82, Neuroticism: 0.42}
	if got.Decision.Threshold != 0.6 || len(got.Decision.Aliases) != 0 {
		t.Errorf("unexpected decision defaults: %+v", got.Decision)
	}
	if got.Nickname != "Yachiyo" || got.LogLevel != LogInfo || got.BigFive != wantBigFive || got.Initiative.Threshold != 0.9 {
		t.Errorf("unexpected defaults: nickname=%q, log level=%q, BigFive=%+v, threshold=%v",
			got.Nickname, got.LogLevel, got.BigFive, got.Initiative.Threshold)
	}
	if got.Gateways.Wsjson != (Gateway{Enabled: false, Port: 16899}) {
		t.Errorf("unexpected gateway: %+v", got.Gateways.Wsjson)
	}
	checkWarnings(t, warns,
		ywarning.FieldMissing("nickname", "Yachiyo"),
		ywarning.FieldMissing("log.level", "info"),
		ywarning.FieldMissing("core.bigfive", fmt.Sprintf("%#v", wantBigFive)),
		ywarning.New("gateway", "Gateways are closed. Yachiyo may not notice any input."),
		ywarning.FieldMissing("initiative.threshold", "0.9"),
	)
}

func TestConfigParseInvalidLogLevel(t *testing.T) {
	got, warns, err := Parse([]byte(strings.Replace(example, "level: DeBuG", "level: trace", 1)))
	if err != nil {
		t.Fatal(err)
	}
	if got.LogLevel != LogInfo {
		t.Errorf("log level = %q, want %q", got.LogLevel, LogInfo)
	}
	checkWarnings(t, warns, ywarning.FieldIncorrect("log.level", "info"))
}

func TestConfigParseInvalidFields(t *testing.T) {
	t.Run("decision threshold out of range", func(t *testing.T) {
		_, _, err := Parse([]byte(strings.Replace(example, "threshold: 0.8", "threshold: 1.1", 1)))
		if !errors.Is(err, yerror.ErrFieldInvalid) || !strings.Contains(err.Error(), "decision.threshold") {
			t.Fatalf("unexpected error: %v", err)
		}
	})

	t.Run("malformed YAML", func(t *testing.T) {
		_, warns, err := Parse([]byte("prompt: ["))
		if err == nil || !strings.Contains(err.Error(), "config unmarshal error") || len(warns) != 0 {
			t.Fatalf("Parse() returned warnings %v and error %v, want a YAML error only", warns, err)
		}
	})

	t.Run("missing and incomplete fields", func(t *testing.T) {
		data := `core:
  bigfive: {openness: 0.5}
gateway:
  wsjson: {enabled: true}
` + exampleRoles + exampleProviders
		_, _, err := Parse([]byte(data))
		if !errors.Is(err, yerror.ErrFieldRequired) || !errors.Is(err, yerror.ErrFieldIncomplete) {
			t.Fatalf("Parse() error = %v, want joined required and incomplete field errors", err)
		}
		for _, field := range []string{"prompt.system", "prompt.compress", "initiative.energy", "core.bigfive", "gateway.wsjson"} {
			if !strings.Contains(err.Error(), field) {
				t.Errorf("Parse() error = %v, want an error for %s", err, field)
			}
		}
	})

	t.Run("Big Five out of range", func(t *testing.T) {
		data := strings.NewReplacer("openness: 0", "openness: -0.1", "extraversion: 1", "extraversion: 1.1").Replace(example)
		_, _, err := Parse([]byte(data))
		if !errors.Is(err, yerror.ErrFieldInvalid) {
			t.Fatalf("Parse() error = %v, want %v", err, yerror.ErrFieldInvalid)
		}
		for _, field := range []string{"core.bigfive.openness", "core.bigfive.extraversion"} {
			if !strings.Contains(err.Error(), field) {
				t.Errorf("Parse() error = %v, want an error for %s", err, field)
			}
		}
	})
}

func TestConfigParseChatRoleValidation(t *testing.T) {
	tests := []struct {
		name, chat string
		required   bool
	}{
		{name: "missing", chat: "", required: true},
		{name: "empty", chat: "    chat: []\n", required: true},
		{name: "disabled", chat: "    chat: [backup]\n", required: false},
		{name: "unknown", chat: "    chat: [unknown]\n", required: false},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			data := exampleConfig + "llm:\n  roles:\n" + tc.chat + "    decision: [deepseek]\n" + exampleProviders
			_, warns, err := Parse([]byte(data))
			if err == nil || !strings.Contains(err.Error(), "llm.roles.chat: No available chat provider") {
				t.Fatalf("Parse() error = %v, want no available chat provider", err)
			}
			if errors.Is(err, yerror.ErrFieldRequired) != tc.required {
				t.Errorf("Parse() error = %v, want field required = %t", err, tc.required)
			}
			checkWarnings(t, warns)
		})
	}
}

func TestConfigParseDecisionRoleWarnings(t *testing.T) {
	unavailable := ywarning.New("llm.roles.decision",
		"No available decision provider is provided. Test-Yachiyo would not answer any non-related group message.")
	missing := ywarning.FieldMissing("llm.roles.decision", "empty")
	tests := []struct {
		name, decision string
		wantWarns      []ywarning.Warning
	}{
		{name: "missing", decision: "", wantWarns: []ywarning.Warning{missing, unavailable}},
		{name: "empty", decision: "    decision: []\n", wantWarns: []ywarning.Warning{missing, unavailable}},
		{name: "unavailable", decision: "    decision: [backup, unknown]\n", wantWarns: []ywarning.Warning{unavailable}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			data := exampleConfig + "llm:\n  roles:\n    chat: [deepseek]\n" + tc.decision + exampleProviders
			got, warns, err := Parse([]byte(data))
			if err != nil {
				t.Fatal(err)
			}
			if len(got.LLM.Role.Decision) != 0 {
				t.Errorf("decision providers = %v, want none", got.LLM.Role.Decision)
			}
			checkWarnings(t, warns, tc.wantWarns...)
		})
	}
}

func TestConfigParseProviderValidation(t *testing.T) {
	tests := []struct {
		name, providers string
		wantErr         error
		wantDetail      string
	}{
		{name: "missing providers", providers: "", wantErr: yerror.ErrFieldRequired, wantDetail: "llm.providers: field required"},
		{
			name:       "duplicate after trimming",
			providers:  strings.Replace(exampleProviders, "name: backup", `name: " deepseek"`, 1),
			wantErr:    yerror.ErrFieldInvalid,
			wantDetail: `llm.providers[2].name duplicate "deepseek"`,
		},
		{
			name:       "blank name",
			providers:  strings.Replace(exampleProviders, "name: backup", `name: "   "`, 1),
			wantErr:    yerror.ErrFieldInvalid,
			wantDetail: "llm.providers[2].name cannot be empty",
		},
		{
			name:       "missing secret",
			providers:  strings.Replace(exampleProviders, "      secret: backup-test-key\n", "", 1),
			wantErr:    yerror.ErrFieldIncomplete,
			wantDetail: "llm.providers[2]: field incomplete",
		},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			_, _, err := Parse([]byte(exampleConfig + exampleRoles + tc.providers))
			if !errors.Is(err, tc.wantErr) || !strings.Contains(err.Error(), tc.wantDetail) {
				t.Errorf("Parse() error = %v, want %v containing %q", err, tc.wantErr, tc.wantDetail)
			}
		})
	}
}

func TestConfigLoad(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "config.yaml")
	system := filepath.Join(dir, "system.md")
	compress := filepath.Join(dir, "compress.md")

	const systemPrompt = "System prompt\n"
	const compressPrompt = "Compression prompt\n"
	write := func(t *testing.T, path, content string) {
		t.Helper()
		if err := os.WriteFile(path, []byte(content), 0600); err != nil {
			t.Fatal(err)
		}
	}

	data := strings.NewReplacer(
		"./prompt/system.md", fmt.Sprintf("%q", filepath.ToSlash(system)),
		"./prompt/compress.md", fmt.Sprintf("%q", filepath.ToSlash(compress)),
		"level: DeBuG", "level: trace",
	).Replace(example)
	write(t, path, data)
	write(t, system, systemPrompt)
	write(t, compress, compressPrompt)

	got, warns, err := Load(path)
	if err != nil {
		t.Fatal(err)
	}
	if want := (Prompt{System: systemPrompt, Compress: compressPrompt}); got.Prompt != want {
		t.Errorf("Load() prompts = %+v, want %+v", got.Prompt, want)
	}
	checkWarnings(t, warns, ywarning.FieldIncorrect("log.level", "info"))

	t.Run("missing config file", func(t *testing.T) {
		_, warns, err := Load(filepath.Join(dir, "missing.yaml"))
		if !errors.Is(err, os.ErrNotExist) || !strings.Contains(err.Error(), "failed to read config") {
			t.Errorf("Load() error = %v, want missing config file", err)
		}
		checkWarnings(t, warns)
	})

	t.Run("invalid config", func(t *testing.T) {
		invalid := filepath.Join(dir, "invalid.yaml")
		write(t, invalid, strings.Replace(data, "    chat: [backup, \" qwen \", unknown, deepseek]", "    chat: []", 1))
		_, warns, err := Load(invalid)
		if !errors.Is(err, yerror.ErrFieldRequired) || !strings.Contains(err.Error(), "llm.roles.chat: field required") {
			t.Errorf("Load() error = %v, want missing chat role", err)
		}
		checkWarnings(t, warns, ywarning.FieldIncorrect("log.level", "info"))
	})

	for _, prompt := range []struct{ name, path string }{{"system", system}, {"compress", compress}} {
		t.Run("missing "+prompt.name+" prompt", func(t *testing.T) {
			missingPath := filepath.Join(dir, prompt.name+"-missing.yaml")
			write(t, missingPath, strings.Replace(data, filepath.ToSlash(prompt.path), filepath.ToSlash(prompt.path)+".missing", 1))
			_, warns, err := Load(missingPath)
			if !errors.Is(err, os.ErrNotExist) || !strings.Contains(err.Error(), "failed to read "+prompt.name+" prompt") {
				t.Errorf("Load() error = %v, want missing %s prompt", err, prompt.name)
			}
			checkWarnings(t, warns, ywarning.FieldIncorrect("log.level", "info"))
		})
	}
}

func checkWarnings(t *testing.T, got []ywarning.Warning, want ...ywarning.Warning) {
	t.Helper()
	if !slices.Equal(got, want) {
		t.Errorf("warnings = %v, want %v", got, want)
	}
}
