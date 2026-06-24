class Application {
  final String id;
  final String jobTitle;
  final String company;
  final String logoLabel;
  final String status; // pending | interview | accepted | rejected | saved
  final String appliedAt;
  final double matchScore; // 0.0–1.0 — likelihood of acceptance

  const Application({
    required this.id,
    required this.jobTitle,
    required this.company,
    required this.logoLabel,
    required this.status,
    required this.appliedAt,
    this.matchScore = 0.0,
  });
}
