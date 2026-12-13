package action

type OCCEmotion struct {
	Type      string
	Intensity float64
}

type Affect struct {
	Octants   string
	Pleasure  float64
	Arousal   float64
	Dominance float64
	Actives   []OCCEmotion
}

type Concern struct {
	CreateAt  int64
	Intensity float64
	Memory    float64
	Content   string
}

type RuntimeState struct {
	BaseAction
	Timetick int64
	Energy   float64
	Affect   Affect
	Concerns []Concern
}

func (*RuntimeState) action() {}
