// The implement of this file is generally based on ALMA.
// See https://doi.org/10.1145/1082473.1082478, ALMA – A Layered Model of Affect
package state

import (
	"fmt"
	"math"
	"yachiyo/yachiyo-util/ymath"
)

// The PAD Space.
//
// X = Pleasure, Y = Arousal, Z = Dominance
type PAD struct {
	ymath.Vector3
}

func (p PAD) Pleasure() float64  { return p.X }
func (p PAD) Arousal() float64   { return p.Y }
func (p PAD) Dominance() float64 { return p.Z }

// Return a readable string of PAD, using types in the papper.
func (p PAD) Category() string {
	var strength string

	length := p.Length()
	sqrt3 := math.Sqrt(3)

	// simple implement, sqrt(3) may not be suitable
	if length < sqrt3/3 {
		strength = "slightly"
	} else if length < sqrt3/3*2 {
		strength = "moderately"
	} else {
		strength = "highly"
	}

	return fmt.Sprintf("<%s %s>", strength, p.Octants())
}

func (p PAD) Octants() string {
	var types string
	switch {
	case p.X > 0 && p.Y > 0 && p.Z > 0:
		types = "Exuberant"
	case p.X > 0 && p.Y > 0 && p.Z < 0:
		types = "Dependent"
	case p.X > 0 && p.Y < 0 && p.Z > 0:
		types = "Relaxed"
	case p.X > 0 && p.Y < 0 && p.Z < 0:
		types = "Docile"
	case p.X < 0 && p.Y < 0 && p.Z < 0:
		types = "Bored"
	case p.X < 0 && p.Y < 0 && p.Z > 0:
		types = "Disdainful"
	case p.X < 0 && p.Y > 0 && p.Z < 0:
		types = "Anxious"
	case p.X < 0 && p.Y > 0 && p.Z > 0:
		types = "Hostile"
	default:
		types = "Undefined"
	}
	return types
}

func (p PAD) String() string {
	measure := func(num float64) string {
		num = math.Abs(num)
		if num == 0 {
			return "neutral"
		} else if num < 1.0/3 {
			return "slightly"
		} else if num < 2.0/3 {
			return "moderately"
		} else {
			return "highly"
		}
	}

	var _p, _a, _d string
	if p.X > 0 {
		_p = "pleasant"
	} else if p.X < 0 {
		_p = "unpleasant"
	} else {
		_p = "pleasure"
	}

	if p.Y > 0 {
		_a = "aroused"
	} else if p.Y < 0 {
		_a = "unaroused"
	} else {
		_a = "arousal"
	}

	if p.Z > 0 {
		_d = "dominant"
	} else if p.Z < 0 {
		_d = "submissive"
	} else {
		_d = "dominance"
	}

	return fmt.Sprintf("<%s: %s(%f), %s: %s(%f), %s: %s(%f)>",
		_p, measure(p.X), p.X,
		_a, measure(p.Y), p.Y,
		_d, measure(p.Z), p.Z,
	)
}

// OCC emotions in PAD space, using types in the papper.
type OCCEmotionType struct {
	ymath.Vector3
	Name string
}

type OCCEmotion struct {
	Type      OCCEmotionType
	Intensity float64 // should be in [0, 1]
}

var (
	Admiration     = OCCEmotionType{X: 0.5, Y: 0.3, Z: -0.2, Name: "Admiration"}
	Anger          = OCCEmotionType{X: -0.51, Y: 0.59, Z: 0.25, Name: "Anger"}
	Disliking      = OCCEmotionType{X: -0.4, Y: 0.2, Z: 0.1, Name: "Disliking"}
	Disappointment = OCCEmotionType{X: -0.3, Y: 0.1, Z: -0.4, Name: "Disappointment"}
	Distress       = OCCEmotionType{X: -0.4, Y: -0.2, Z: -0.5, Name: "Distress"}
	Fear           = OCCEmotionType{X: -0.64, Y: 0.60, Z: -0.43, Name: "Fear"}
	FearsConfirmed = OCCEmotionType{X: -0.5, Y: -0.3, Z: -0.7, Name: "FearsConfirmed"}
	Gloating       = OCCEmotionType{X: 0.3, Y: -0.3, Z: -0.1, Name: "Gloating"}
	Gratification  = OCCEmotionType{X: 0.6, Y: 0.5, Z: 0.4, Name: "Gratification"}
	Gratitude      = OCCEmotionType{X: 0.4, Y: 0.2, Z: -0.3, Name: "Gratitude"}
	HappyFor       = OCCEmotionType{X: 0.4, Y: 0.2, Z: 0.2, Name: "HappyFor"}
	Hate           = OCCEmotionType{X: -0.6, Y: 0.6, Z: 0.3, Name: "Hate"}
	Hope           = OCCEmotionType{X: 0.2, Y: 0.2, Z: -0.1, Name: "Hope"}
	Joy            = OCCEmotionType{X: 0.4, Y: 0.2, Z: 0.1, Name: "Joy"}
	Liking         = OCCEmotionType{X: 0.40, Y: 0.16, Z: -0.24, Name: "Liking"}
	Love           = OCCEmotionType{X: 0.3, Y: 0.1, Z: 0.2, Name: "Love"}
	Pity           = OCCEmotionType{X: -0.4, Y: -0.2, Z: -0.5, Name: "Pity"}
	Pride          = OCCEmotionType{X: 0.4, Y: 0.3, Z: 0.3, Name: "Pride"}
	Relief         = OCCEmotionType{X: 0.2, Y: -0.3, Z: 0.4, Name: "Relief"}
	Remorse        = OCCEmotionType{X: -0.3, Y: 0.1, Z: -0.6, Name: "Remorse"}
	Reproach       = OCCEmotionType{X: -0.3, Y: -0.1, Z: 0.4, Name: "Reproach"}
	Resentment     = OCCEmotionType{X: -0.2, Y: -0.3, Z: -0.2, Name: "Resentment"}
	Satisfaction   = OCCEmotionType{X: 0.3, Y: -0.2, Z: 0.4, Name: "Satisfaction"}
	Shame          = OCCEmotionType{X: -0.3, Y: 0.1, Z: -0.6, Name: "Shame"}
)

var OCCEmotionMap = map[string]OCCEmotionType{
	"Admiration":     Admiration,
	"Anger":          Anger,
	"Disliking":      Disliking,
	"Disappointment": Disappointment,
	"Distress":       Distress,
	"Fear":           Fear,
	"FearsConfirmed": FearsConfirmed,
	"Gloating":       Gloating,
	"Gratification":  Gratification,
	"Gratitude":      Gratitude,
	"HappyFor":       HappyFor,
	"Hate":           Hate,
	"Hope":           Hope,
	"Joy":            Joy,
	"Liking":         Liking,
	"Love":           Love,
	"Pity":           Pity,
	"Pride":          Pride,
	"Relief":         Relief,
	"Remorse":        Remorse,
	"Reproach":       Reproach,
	"Resentment":     Resentment,
	"Satisfaction":   Satisfaction,
	"Shame":          Shame,
}

// The Big Five personality traits.
// Every value should be in [0, 1]
//
// https://en.wikipedia.org/wiki/Big_Five_personality_traits
type BigFive struct {
	Openness          float64
	Conscientiousness float64
	Extraversion      float64
	Agreeableness     float64
	Neuroticism       float64
}

// Describe a point floating in the space.
type Point struct {
	Position PAD // (x, y, z)
}

func (p Point) Octants() string    { return p.Position.Octants() }
func (p Point) Category() string   { return p.Position.Category() }
func (p Point) Pleasure() float64  { return p.Position.Pleasure() }
func (p Point) Arousal() float64   { return p.Position.Arousal() }
func (p Point) Dominance() float64 { return p.Position.Dominance() }

func (p *Point) Move(step ymath.Vector3) {
	result := p.Position.Add(step)
	p.Position = PAD{
		X: Clamp(result.X, -1, 1),
		Y: Clamp(result.Y, -1, 1),
		Z: Clamp(result.Z, -1, 1),
	}
}

func Clamp(n, a, b float64) float64 {
	if a > b {
		a, b = b, a
	}
	if n < a {
		return a
	}
	if n > b {
		return b
	}
	return n
}

type Engine struct {
	Default  PAD          // The default mood
	Current  Point        // The current point
	Emotions []OCCEmotion // Current OCCEmotion
}

// Recommend to use only when BigFive values significantly changed.
func NewEngine(b BigFive, p *PAD, e *[]OCCEmotion) Engine {
	defaultMood := ymath.Vector3{
		X: 0.21*b.Extraversion + 0.59*b.Agreeableness + 0.19*b.Neuroticism,
		Y: 0.15*b.Openness + 0.30*b.Agreeableness - 0.57*b.Neuroticism,
		Z: 0.25*b.Openness + 0.17*b.Conscientiousness + 0.60*b.Extraversion - 0.32*b.Agreeableness,
	}

	var emotions []OCCEmotion = make([]OCCEmotion, 0)
	var position PAD = PAD{defaultMood}

	if p != nil {
		position = *p
	}

	if e != nil {
		emotions = *e
	}

	return Engine{
		Default: PAD{
			Vector3: defaultMood,
		},
		Current: Point{
			Position: position,
		},
		Emotions: emotions,
	}
}

func (e *Engine) VirtualMoodCenter() ymath.Vector3 {
	var result ymath.Vector3
	for _, emotion := range e.Emotions {
		vector := emotion.Type.Scale(emotion.Intensity)
		result = result.Add(vector)
	}
	return ymath.Vector3{
		X: math.Tanh(result.X * 0.5),
		Y: math.Tanh(result.Y * 0.5),
		Z: math.Tanh(result.Z * 0.5),
	}
}

func (e *Engine) Press(emotion OCCEmotion) {
	e.Emotions = append(e.Emotions, emotion)
}

// Simulate, and step according seconds.
// `dc`: dynamic center, where the mood returns when no emotion exists.
func (e *Engine) Simulate(seconds float64, dc PAD) {
	const (
		decayTau float64 = 4.0 * 60 // emotion decay
		boundary float64 = 2e-2     // emotion delete boundary
		// About these determins that emotion disappear in ~15.6 min,
		// as the emotion's original intensity is 1.

		pushTau   float64 = 1.5 * 60 // ~63% move spends ~90s (~95% in 4.5min)
		returnTau float64 = 60 * 60  // ~63% return spends ~60min (~95% in 3h)
	)

	var emotions = make([]OCCEmotion, 0, len(e.Emotions))
	var totalIntensity float64 = 0
	for _, emotion := range e.Emotions {
		emotion.Intensity *= math.Exp(-seconds / decayTau)
		if emotion.Intensity >= boundary {
			emotions = append(emotions, emotion)
			totalIntensity += emotion.Intensity
		}
	}

	e.Emotions = emotions

	offset := e.VirtualMoodCenter()
	target := ymath.Vector3{
		X: Clamp(dc.X+offset.X, -1, 1),
		Y: Clamp(dc.Y+offset.Y, -1, 1),
		Z: Clamp(dc.Z+offset.Z, -1, 1),
	}

	s := math.Min(1, totalIntensity)
	k := s*1.0/pushTau + (1-s)*1.0/returnTau
	p := math.Exp(-k * seconds)

	cur := e.Current.Position.Vector3
	next := target.Add(cur.Sub(target).Scale(p))
	// next position = target + (current - target) * remaining percentage

	e.Current.Position = PAD{
		X: Clamp(next.X, -1, 1),
		Y: Clamp(next.Y, -1, 1),
		Z: Clamp(next.Z, -1, 1),
	}
}
