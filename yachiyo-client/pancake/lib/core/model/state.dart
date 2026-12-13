class RuntimeState {
  final DateTime timetick;
  final double energy;
  final RuntimeAffect affect;
  final List<Concern> concerns;

  RuntimeState({
    required this.timetick,
    required this.energy,
    required this.affect,
    required this.concerns,
  });
}

class RuntimeAffect{
  final String octants;
  final double pleasure;
  final double arousal;
  final double dominance;
  final List<OCCEmotion> actives;

  RuntimeAffect({required this.octants, required this.pleasure, required this.arousal, required this.dominance, required this.actives});
}

class OCCEmotion {
  final String type;
  final double intensity;

  OCCEmotion({required this.type, required this.intensity});
}

class Concern {
  final DateTime createAt;
  final double intensity;
  final double memory;
  final String content;

  Concern({
    required this.createAt,
    required this.intensity,
    required this.memory,
    required this.content,
  });
}
