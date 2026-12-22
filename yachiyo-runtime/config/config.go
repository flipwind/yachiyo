package config

import (
	"errors"
	"fmt"
	"os"
	"strings"
	"yachiyo/yachiyo-util/yerror"
	"yachiyo/yachiyo-util/ywarning"

	"go.yaml.in/yaml/v4"
)

type fileBigfive struct {
	Openness          *float64 `yaml:"openness"`
	Conscientiousness *float64 `yaml:"conscientiousness"`
	Extraversion      *float64 `yaml:"extraversion"`
	Agreeableness     *float64 `yaml:"agreeableness"`
	Neuroticism       *float64 `yaml:"neuroticism"`
}

type fileGateway struct {
	Enabled *bool  `yaml:"enabled"`
	Port    *int64 `yaml:"port"`
}

type fileFactor struct {
	Curve  *string  `yaml:"curve"`
	Value  *float64 `yaml:"value"`
	Max    *float64 `yaml:"max"`
	Weight *float64 `yaml:"weight"`
}

type fileProvider struct {
	Enabled  *bool   `yaml:"enabled"`
	Name     *string `yaml:"name"`
	BaseUrl  *string `yaml:"base_url"`
	Secret   *string `yaml:"secret"`
	Model    *string `yaml:"model"`
	Decision *bool   `yaml:"decision"` //exhaustruct:optional
}

type fileRole struct {
	Chat     *[]string `yaml:"chat"`
	Decision *[]string `yaml:"decision"`
}

type file struct {
	Nickname *string `yaml:"nickname"`
	Log      struct {
		Level *string `yaml:"level"`
	} `yaml:"log"`
	Prompt struct {
		System   *string `yaml:"system"`
		Compress *string `yaml:"compress"`
	} `yaml:"prompt"`
	Core struct {
		Bigfive fileBigfive `yaml:"bigfive"`
	} `yaml:"core"`
	Decision struct {
		Threshold *float64 `yaml:"threshold"`
		Aliases   []string `yaml:"aliases"`
	} `yaml:"decision"`
	Gateway struct {
		Wsjson fileGateway `yaml:"wsjson"`
	} `yaml:"gateway"`
	Initiative struct {
		Energy struct {
			Curve *string `yaml:"curve"`
		} `yaml:"energy"`
		Threshold *float64 `yaml:"threshold"`
		Factors   struct {
			Sociability fileFactor `yaml:"sociability"`
			Alonetime   fileFactor `yaml:"alonetime"`
			Daytime     fileFactor `yaml:"daytime"`
		} `yaml:"factors"`
	} `yaml:"initiative"`
	LLM struct {
		Roles     fileRole       `yaml:"roles"`
		Providers []fileProvider `yaml:"providers"`
	} `yaml:"llm"`
}

type LogLevel string

const (
	LogInfo  LogLevel = "info"
	LogDebug LogLevel = "debug"
)

type BigFive struct {
	Openness, Conscientiousness, Extraversion, Agreeableness, Neuroticism float64
}

type Prompt struct {
	System, Compress string
}

type Gateway struct {
	Enabled bool
	Port    int64
}

type Gateways struct {
	Wsjson Gateway
}

type Initiative struct {
	Threshold   float64
	EnergyCurve string
}

type Decision struct {
	Threshold float64
	Aliases   []string
}

type LLMProvider struct {
	Enabled  bool
	Name     string
	BaseURL  string
	Secret   string
	Model    string
	Decision bool //exhaustruct:optional
}

type LLMRole struct {
	Chat     []LLMProvider
	Decision []LLMProvider
}

type LLM struct {
	Role      LLMRole
	Providers map[string]LLMProvider
}

type Config struct {
	Nickname   string
	LogLevel   LogLevel
	BigFive    BigFive
	Prompt     Prompt
	Gateways   Gateways
	Initiative Initiative
	Decision   Decision
	LLM        LLM
}

var defaultBigFive = BigFive{
	Openness:          0.92,
	Conscientiousness: 0.65,
	Extraversion:      0.88,
	Agreeableness:     0.82,
	Neuroticism:       0.42,
}

const (
	defaultName              = "Yachiyo"
	defaultThreshold         = 0.9
	defaultDecisionThreshold = 0.6
)

func Load(path string) (Config, []ywarning.Warning, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return Config{}, nil, fmt.Errorf("failed to read config: %w", err)
	}

	config, warns, err := Parse(data)
	if err != nil {
		return Config{}, warns, err
	}

	system, err := os.ReadFile(config.Prompt.System)
	if err != nil {
		return Config{}, warns, fmt.Errorf("failed to read system prompt: %w", err)
	}
	config.Prompt.System = string(system)

	compress, err := os.ReadFile(config.Prompt.Compress)
	if err != nil {
		return Config{}, warns, fmt.Errorf("failed to read compress prompt: %w", err)
	}
	config.Prompt.Compress = string(compress)

	return config, warns, nil
}

func Parse(data []byte) (Config, []ywarning.Warning, error) {
	var f file
	var config Config
	if err := yaml.Unmarshal(data, &f); err != nil {
		return Config{}, nil, fmt.Errorf("config unmarshal error: %w", err)
	}

	warns := make([]ywarning.Warning, 0)
	errs := make([]error, 0)

	required := func(field string) {
		errs = append(errs, fmt.Errorf("%v: %w", field, yerror.ErrFieldRequired))
	}

	incomplete := func(field string) {
		errs = append(errs, fmt.Errorf("%v: %w", field, yerror.ErrFieldIncomplete))
	}

	missing := func(field string, defaultValue string) {
		warns = append(warns, ywarning.FieldMissing(field, defaultValue))
	}

	// nickname
	config.Nickname = defaultName
	if f.Nickname == nil {
		missing("nickname", defaultName)
	} else {
		config.Nickname = *f.Nickname
	}

	// decision
	config.Decision = Decision{Threshold: defaultDecisionThreshold, Aliases: f.Decision.Aliases}
	if f.Decision.Threshold != nil {
		config.Decision.Threshold = *f.Decision.Threshold
	}
	if t := config.Decision.Threshold; !(t >= 0 && t <= 1) {
		errs = append(errs, fmt.Errorf("decision.threshold should be in [0, 1], found %v: %w", t, yerror.ErrFieldInvalid))
	}

	// log.level
	config.LogLevel = LogInfo
	if f.Log.Level == nil {
		missing("log.level", string(LogInfo))
	} else {
		switch LogLevel(strings.ToLower(*f.Log.Level)) {
		case LogInfo:
		case LogDebug:
			config.LogLevel = LogDebug
		default:
			warns = append(warns, ywarning.FieldIncorrect("log.level", string(LogInfo)))
		}
	}

	// prompt
	if f.Prompt.System == nil {
		required("prompt.system")
	} else {
		config.Prompt.System = *f.Prompt.System
	}

	if f.Prompt.Compress == nil {
		required("prompt.compress")
	} else {
		config.Prompt.Compress = *f.Prompt.Compress
	}

	// core.bigfive
	config.BigFive = defaultBigFive
	fields := []*float64{
		f.Core.Bigfive.Openness,
		f.Core.Bigfive.Conscientiousness,
		f.Core.Bigfive.Extraversion,
		f.Core.Bigfive.Agreeableness,
		f.Core.Bigfive.Neuroticism,
	}
	missingFields := 0
	for _, field := range fields {
		if field == nil {
			missingFields++
		}
	}

	if missingFields == 5 {
		missing("core.bigfive", fmt.Sprintf("%#v", defaultBigFive))
	} else if missingFields > 0 && missingFields < 5 {
		incomplete("core.bigfive")
	} else {
		config.BigFive = BigFive{
			Openness:          *f.Core.Bigfive.Openness,
			Conscientiousness: *f.Core.Bigfive.Conscientiousness,
			Extraversion:      *f.Core.Bigfive.Extraversion,
			Agreeableness:     *f.Core.Bigfive.Agreeableness,
			Neuroticism:       *f.Core.Bigfive.Neuroticism,
		}

		parts := []struct {
			name  string
			value float64
		}{
			{"openness", config.BigFive.Openness},
			{"conscientiousness", config.BigFive.Conscientiousness},
			{"extraversion", config.BigFive.Extraversion},
			{"agreeableness", config.BigFive.Agreeableness},
			{"neuroticism", config.BigFive.Neuroticism},
		}

		for _, p := range parts {
			if p.value < 0 || p.value > 1 {
				errs = append(errs, fmt.Errorf("core.bigfive.%s should be in [0, 1], found %v: %w", p.name, p.value, yerror.ErrFieldInvalid))
			}
		}
	}

	// gateway
	gateway := func(name string, g fileGateway) Gateway {
		if g.Enabled == nil || g.Port == nil {
			incomplete(name)
			return Gateway{Enabled: false, Port: 0}
		}
		return Gateway{Enabled: *g.Enabled, Port: *g.Port}
	}

	config.Gateways = Gateways{
		Wsjson: gateway("gateway.wsjson", f.Gateway.Wsjson),
	}

	gatewayAnyEnabled := config.Gateways.Wsjson.Enabled
	if !gatewayAnyEnabled {
		warns = append(warns, ywarning.New("gateway",
			fmt.Sprintf("Gateways are closed. %v may not notice any input.", config.Nickname)))
	}

	// initiative.energy
	if f.Initiative.Energy.Curve == nil {
		required("initiative.energy")
	} else {
		config.Initiative.EnergyCurve = *f.Initiative.Energy.Curve
	}

	// initiative.threshold
	config.Initiative.Threshold = defaultThreshold
	if f.Initiative.Threshold == nil {
		missing("initiative.threshold", fmt.Sprint(defaultThreshold))
	} else {
		config.Initiative.Threshold = *f.Initiative.Threshold
	}

	// llm
	if f.LLM.Roles.Chat == nil || len(*f.LLM.Roles.Chat) == 0 {
		required("llm.roles.chat")
	}

	if f.LLM.Roles.Decision == nil || len(*f.LLM.Roles.Decision) == 0 {
		missing("llm.roles.decision", "empty")
	}

	if len(f.LLM.Providers) == 0 {
		required("llm.providers")
	}

	config.LLM.Providers = make(map[string]LLMProvider, len(f.LLM.Providers))

	for i, p := range f.LLM.Providers {
		pDecision := false

		if p.Enabled == nil || p.Name == nil || p.BaseUrl == nil || p.Secret == nil || p.Model == nil {
			incomplete(fmt.Sprintf("llm.providers[%v]", i))
			continue
		}

		if p.Decision != nil {
			pDecision = *p.Decision
		}

		name := strings.TrimSpace(*p.Name)
		if name == "" {
			errs = append(errs, fmt.Errorf("llm.providers[%v].name cannot be empty: %w", i, yerror.ErrFieldInvalid))
			continue
		}

		if _, exists := config.LLM.Providers[name]; exists {
			errs = append(errs, fmt.Errorf("llm.providers[%v].name duplicate %q: %w", i, name, yerror.ErrFieldInvalid))
			continue
		}

		config.LLM.Providers[name] = LLMProvider{
			Enabled:  *p.Enabled,
			Name:     name,
			BaseURL:  *p.BaseUrl,
			Secret:   *p.Secret,
			Model:    *p.Model,
			Decision: pDecision,
		}
	}

	// llm role: chat
	validChatProviderFound := false
	if f.LLM.Roles.Chat != nil && len(*f.LLM.Roles.Chat) != 0 {
		for _, c := range *f.LLM.Roles.Chat {
			name := strings.TrimSpace(c)
			if p, ok := config.LLM.Providers[name]; ok && p.Enabled {
				config.LLM.Role.Chat = append(config.LLM.Role.Chat, config.LLM.Providers[name])
				validChatProviderFound = true
			}
		}
	}

	// llm role: decision
	validDecisionProviderFound := false
	if f.LLM.Roles.Decision != nil && len(*f.LLM.Roles.Decision) != 0 {
		for _, c := range *f.LLM.Roles.Decision {
			name := strings.TrimSpace(c)
			if p, ok := config.LLM.Providers[name]; ok && p.Enabled && p.Decision {
				config.LLM.Role.Decision = append(config.LLM.Role.Decision, config.LLM.Providers[name])
				validDecisionProviderFound = true
			}
		}
	}

	if !validChatProviderFound {
		errs = append(errs, fmt.Errorf("llm.roles.chat: No available chat provider is provided. %v may not process any input.", config.Nickname))
	}

	if !validDecisionProviderFound {
		warns = append(warns, ywarning.New("llm.roles.decision", fmt.Sprintf("No available decision provider is provided. %v would not answer any non-related group message.", config.Nickname)))
	}

	if err := errors.Join(errs...); err != nil {
		return Config{}, warns, fmt.Errorf("config invalid: %w", err)
	}

	return config, warns, nil
}
