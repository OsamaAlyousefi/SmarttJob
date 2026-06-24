import 'package:smart_job/domain/models/job.dart';
import 'package:smart_job/domain/models/profile.dart';
import 'package:smart_job/domain/models/application.dart';
import 'package:smart_job/presentation/screens/cv_enhance_screen.dart';
import 'package:smart_job/theme/app_colors.dart';

/// Realistic mock data modelled after the Flutter app's mock services.
/// Replace with real repository data once wired.
class MockData {
  MockData._();

  static final profile = Profile(
    firstName: 'Amal',
    lastName: 'Rahman',
    email: 'amal.rahman@uni.ac.ae',
    photoLabel: 'AR',
    title: 'Final-year CS student',
    location: 'Dubai, UAE',
    publicProfileEnabled: true,
  );

  static final jobs = <Job>[
    Job(
      id: 'j1',
      title: 'Junior Flutter Developer',
      companyName: 'Careem',
      logoLabel: 'CA',
      source: 'Adzuna',
      postedLabel: 'Posted 2 days ago',
      location: 'Dubai, UAE · Hybrid',
      salary: 'AED 3k–4k / mo',
      jobType: 'fullTime',
      workMode: 'hybrid',
      matchScore: 0.89,
      isSaved: true,
      hasEasyApply: true,
      skills: ['Flutter', 'Dart', 'Firebase', 'REST APIs', 'Git'],
      description:
          'Build and maintain our rider-facing mobile app used by millions across the MENA region. Work with a fast-moving squad on real-time ride flows, payments, and accessibility.',
      matchedSkills: ['Flutter', 'Dart', 'Git'],
    ),
    Job(
      id: 'j2',
      title: 'Frontend Intern — Growth Team',
      companyName: 'Tabby',
      logoLabel: 'TB',
      source: 'Adzuna',
      postedLabel: 'Posted today',
      location: 'Remote (UAE)',
      salary: 'AED 2.5k / mo',
      jobType: 'internship',
      workMode: 'remote',
      matchScore: 0.71,
      isSaved: false,
      hasEasyApply: true,
      skills: ['React', 'TypeScript', 'A/B testing'],
      description:
          'Join the growth pod to ship landing pages and onboarding experiments. You will own hypotheses end-to-end with PMs and designers.',
      matchedSkills: ['React', 'TypeScript'],
    ),
    Job(
      id: 'j3',
      title: 'Data Analyst, Operations',
      companyName: 'Noon',
      logoLabel: 'NO',
      source: 'Internal',
      postedLabel: 'Posted 5 days ago',
      location: 'Riyadh, SA · On-site',
      salary: 'AED 4k / mo',
      jobType: 'fullTime',
      workMode: 'onsite',
      matchScore: 0.52,
      isSaved: false,
      hasEasyApply: false,
      skills: ['SQL', 'Python', 'Looker'],
      description:
          'Own the weekly ops dashboard for the fulfilment team. Partner with warehouse ops leads to find leakage, own the metric definitions.',
      matchedSkills: ['SQL'],
    ),
    Job(
      id: 'j4',
      title: 'UX Research Assistant',
      companyName: 'Property Finder',
      logoLabel: 'PF',
      source: 'Adzuna',
      postedLabel: 'Posted 1 week ago',
      location: 'Dubai, UAE · Hybrid',
      salary: 'Not listed',
      jobType: 'partTime',
      workMode: 'hybrid',
      matchScore: 0.64,
      isSaved: true,
      hasEasyApply: true,
      skills: ['User interviews', 'Figma', 'Dovetail'],
      description:
          'Support the senior researcher on discovery studies across buyer and agent journeys. Recruit participants and run note-taking sessions.',
      matchedSkills: ['Figma'],
    ),
  ];

  static final applications = <Application>[
    Application(
      id: 'a1',
      jobTitle: 'Junior Flutter Developer',
      company: 'Careem',
      logoLabel: 'CA',
      status: 'interview',
      appliedAt: '3 days ago',
      matchScore: 0.89,
    ),
    Application(
      id: 'a2',
      jobTitle: 'Frontend Intern',
      company: 'Tabby',
      logoLabel: 'TB',
      status: 'pending',
      appliedAt: '1 day ago',
      matchScore: 0.71,
    ),
    Application(
      id: 'a3',
      jobTitle: 'Mobile Engineer',
      company: 'Swvl',
      logoLabel: 'SW',
      status: 'accepted',
      appliedAt: '2 weeks ago',
      matchScore: 0.82,
    ),
    Application(
      id: 'a4',
      jobTitle: 'Junior iOS Developer',
      company: 'Talabat',
      logoLabel: 'TA',
      status: 'rejected',
      appliedAt: '1 week ago',
      matchScore: 0.38,
    ),
  ];

  // ── CV Enhance mock data ───────────────────────────────────────
  static final cvMetrics = <CVMetric>[
    CVMetric(
      id: 'overall',
      name: 'Overall',
      value: 68,
      color: AppColors.teal,
      blurb:
          'Your CV scores 68/100 overall. The biggest lifts come from strengthening your summary and adding missing keywords.',
      contextSentence:
          '68 means: competitive for most student roles, but you\'re losing interviews to CVs in the 80+ range. Fixing the issues below lifts you to ~88.',
    ),
    CVMetric(
      id: 'ats',
      name: 'ATS',
      value: 72,
      color: AppColors.teal,
      blurb:
          'ATS parsers read your CV at 72% accuracy. Standard section headers and a single-column layout would push this higher.',
      atsImprovement:
          'You\'d gain +12 points by renaming "My Work" → "Experience" and removing the two-column layout on page 2.',
    ),
    CVMetric(
      id: 'match',
      name: 'Match',
      value: 54,
      color: AppColors.warning,
      blurb:
          'Your CV matches 54% of the keywords in your saved jobs. Adding Flutter-specific terms would help the most.',
      targetRole: 'Junior Flutter Developer',
      targetJobsSampleSize: 20,
      jobsLow: 11,
      jobsMid: 7,
      jobsHigh: 2,
      improvementTip:
          'Improving your Skills section alone is projected to raise your average to ~74%.',
    ),
    CVMetric(
      id: 'keywords',
      name: 'Keywords',
      value: 61,
      color: AppColors.warning,
      blurb:
          'You cover 61% of the high-value keywords across your target roles. 9 missing keywords were identified.',
      missingKeywords: [
        'Dart',
        'Provider',
        'REST APIs',
        'Firebase Auth',
        'CI/CD',
        'Git',
        'Unit Testing',
        'Material 3',
        'Hive',
      ],
      presentKeywords: ['Flutter', 'Java', 'Python'],
    ),
  ];

  static final cvIssues = <CVIssue>[
    CVIssue(
      id: 'i1',
      section: 'Summary',
      sev: 'high',
      title: 'Summary is vague and generic',
      sub: 'Recruiters spend ~6 seconds scanning — make it count.',
      why: 'A generic summary like "hard-working student looking for a good opportunity" tells recruiters nothing about your specific skills or value proposition.',
      how: [
        'Open with your role identity (e.g., "Final-year CS student and Flutter developer")',
        'Add a quantified achievement (e.g., "shipped 3 production apps to 2k+ users")',
        'State what you want (e.g., "seeking a mobile-engineering internship")',
      ],
      before: 'Hard-working student looking for a good opportunity to grow.',
      after: 'Final-year CS student and Flutter developer — shipped 3 production apps to 2k+ users. Seeking a mobile-engineering internship where I can own features end-to-end.',
    ),
    CVIssue(
      id: 'i2',
      section: 'Skills',
      sev: 'high',
      title: 'Missing 9 high-value keywords',
      sub: 'Your skills list covers only 3 of 12 terms employers search for.',
      why: 'ATS systems and recruiters filter by keywords. Missing terms like "Dart", "Provider", "Firebase Auth", and "REST APIs" means your CV gets filtered out even when you have the skills.',
      how: [
        'Add all technologies you actually use — don\'t be modest',
        'Include framework-specific terms (Provider, not just "state management")',
        'Add tooling: Git, CI/CD, unit testing',
      ],
      missingKeywords: ['Dart', 'Provider', 'REST APIs', 'Firebase Auth', 'CI/CD', 'Git', 'Unit Testing', 'Material 3', 'Hive'],
      presentKeywords: ['Flutter', 'Java', 'Python'],
    ),
    CVIssue(
      id: 'i3',
      section: 'Experience',
      sev: 'med',
      title: 'Bullet points lack impact verbs',
      sub: '"Was responsible for" and "Helped with" are passive — show ownership.',
      why: 'Action verbs like "rebuilt", "shipped", "automated" demonstrate initiative. Passive language makes you sound like a bystander.',
      how: [
        'Start every bullet with a strong verb: built, shipped, reduced, automated, led',
        'Add scope or numbers where possible',
        'Show outcomes, not just tasks',
      ],
      before: 'Was responsible for maintaining the lab website.',
      after: 'Rebuilt the lab website in Next.js, cutting load time 40% and adding an event-booking flow used by 200+ students.',
    ),
    CVIssue(
      id: 'i4',
      section: 'Projects',
      sev: 'med',
      title: 'No projects section',
      sub: 'Students with projects get 2× more interview callbacks.',
      why: 'Without work experience, projects are the best proof of your skills. A "Projects" section shows you can build real things, not just study theory.',
      how: [
        'Add 2–3 projects with name, tech stack, and one-line outcome',
        'Link to GitHub or live demo if available',
        'Prioritise projects that match your target roles',
      ],
    ),
    CVIssue(
      id: 'i5',
      section: 'Format',
      sev: 'low',
      title: 'Contact line missing LinkedIn',
      sub: 'Minor — but 78% of recruiters check LinkedIn before calling.',
      why: 'A LinkedIn link gives recruiters a quick way to verify your profile and see recommendations. It\'s expected on modern CVs.',
      how: [
        'Add your LinkedIn URL to the contact line',
        'Make sure your LinkedIn headline matches your CV summary',
      ],
    ),
  ];
}
