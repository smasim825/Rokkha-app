enum ContactKind { rescue, relief, medical, information }

class FloodContact {
  const FloodContact({
    required this.id,
    required this.kind,
    required this.nameEn,
    required this.nameBn,
    required this.providesEn,
    required this.providesBn,
    required this.number,
    required this.tel,
    required this.coverageEn,
    required this.coverageBn,
    this.hoursEn,
    this.hoursBn,
    required this.emergencyLine,
    required this.source,
    required this.checkedOn,
  });

  final String id;
  final ContactKind kind;
  final String nameEn;
  final String? nameBn;
  final String providesEn;
  final String providesBn;
  final String number;
  final String tel;
  final String coverageEn;
  final String coverageBn;
  final String? hoursEn;
  final String? hoursBn;
  final bool emergencyLine;
  final String source;
  final String checkedOn;
}

const List<FloodContact> verifiedFloodContacts = [
  FloodContact(
    id: 'fire-102',
    kind: ContactKind.rescue,
    nameEn: 'Fire Service and Civil Defence',
    nameBn: 'ফায়ার সার্ভিস ও সিভিল ডিফেন্স',
    providesEn:
        'Fire and rescue emergencies. Answered at the central control room in Dhaka.',
    providesBn:
        'অগ্নি ও উদ্ধার জরুরি সেবা। ঢাকার কেন্দ্রীয় নিয়ন্ত্রণ কক্ষ থেকে উত্তর দেওয়া হয়।',
    number: '102',
    tel: '102',
    coverageEn: 'Whole country · toll-free',
    coverageBn: 'সারা দেশ · টোল-ফ্রি',
    emergencyLine: true,
    source:
        'https://bangladesh.gov.bd/site/page/aaebba14-f52a-4a3d-98fd-a3f8b911d3d9',
    checkedOn: '2026-11-18',
  ),
  FloodContact(
    id: 'coastguard-16111',
    kind: ContactKind.rescue,
    nameEn: 'Bangladesh Coast Guard',
    nameBn: 'বাংলাদেশ কোস্ট গার্ড',
    providesEn:
        'Emergencies on the coast, in coastal areas, at sea and on waterways.',
    providesBn: 'উপকূল, উপকূলীয় অঞ্চল, সমুদ্র ও নৌপথে জরুরি অবস্থা।',
    number: '16111',
    tel: '16111',
    coverageEn: 'Coast, sea and waterways',
    coverageBn: 'উপকূল, সমুদ্র ও নৌপথ',
    hoursEn: '24 hours',
    hoursBn: '২৪ ঘণ্টা',
    emergencyLine: true,
    source:
        'https://bangladesh.gov.bd/site/page/aaebba14-f52a-4a3d-98fd-a3f8b911d3d9',
    checkedOn: '2026-11-18',
  ),
  FloodContact(
    id: 'gov-333',
    kind: ContactKind.relief,
    nameEn: 'Government information and service line 333',
    nameBn: 'সরকারি তথ্য ও সেবা ৩৩৩',
    providesEn:
        'Ask the Deputy Commissioner or UNO for help during a disaster, and get information on government services.',
    providesBn:
        'দুর্যোগের সময় জেলা প্রশাসক বা ইউএনওর কাছে সাহায্যের আবেদন, এবং সরকারি সেবার তথ্য।',
    number: '333',
    tel: '333',
    coverageEn: 'Whole country (from Bangladesh)',
    coverageBn: 'সারা দেশ (বাংলাদেশ থেকে)',
    hoursEn: '24 hours',
    hoursBn: '২৪ ঘণ্টা',
    emergencyLine: false,
    source:
        'https://bangladesh.gov.bd/site/page/aaebba14-f52a-4a3d-98fd-a3f8b911d3d9',
    checkedOn: '2026-11-18',
  ),
  FloodContact(
    id: 'bdrcs-16226',
    kind: ContactKind.relief,
    nameEn: 'Bangladesh Red Crescent Society',
    nameBn: null,
    providesEn:
        'Information about Red Crescent services, including disaster relief.',
    providesBn: 'রেড ক্রিসেন্টের সেবা, দুর্যোগে ত্রাণসহ, সম্পর্কে তথ্য।',
    number: '16226',
    tel: '16226',
    coverageEn: 'Toll-free',
    coverageBn: 'টোল-ফ্রি',
    hoursEn: '9 am to 5 pm, every day',
    hoursBn: 'প্রতিদিন সকাল ৯টা থেকে বিকাল ৫টা',
    emergencyLine: false,
    source: 'https://bdrcs.org/bdrcs-promotes-its-toll-free-number/',
    checkedOn: '2026-11-18',
  ),
  FloodContact(
    id: 'dghs-16263',
    kind: ContactKind.medical,
    nameEn: 'Health call centre (Shastho Batayon)',
    nameBn: 'স্বাস্থ্য বাতায়ন',
    providesEn:
        'Medical advice by phone from the Directorate General of Health Services. Not an ambulance.',
    providesBn:
        'স্বাস্থ্য অধিদপ্তরের ফোনে চিকিৎসা পরামর্শ। এটি অ্যাম্বুলেন্স সেবা নয়।',
    number: '16263',
    tel: '16263',
    coverageEn: 'Whole country',
    coverageBn: 'সারা দেশ',
    hoursEn: '24 hours',
    hoursBn: '২৪ ঘণ্টা',
    emergencyLine: false,
    source: 'https://dghs.gov.bd/',
    checkedOn: '2026-11-18',
  ),
  FloodContact(
    id: 'modmr-1090',
    kind: ContactKind.information,
    nameEn: 'Disaster early-warning line 1090',
    nameBn: 'দুর্যোগের আগাম বার্তা ১০৯০',
    providesEn:
        'Recorded warnings, free from any mobile. Press 5 for flood and river levels. Not a rescue line.',
    providesBn:
        'রেকর্ড করা সতর্কবার্তা, যেকোনো মোবাইল থেকে বিনামূল্যে। বন্যা ও নদীর পানির খবরের জন্য ৫ চাপুন। এটি উদ্ধার সেবা নয়।',
    number: '1090',
    tel: '1090',
    coverageEn: 'Whole country · toll-free',
    coverageBn: 'সারা দেশ · টোল-ফ্রি',
    hoursEn: '24 hours',
    hoursBn: '২৪ ঘণ্টা',
    emergencyLine: false,
    source:
        'https://bangladesh.gov.bd/site/page/aaebba14-f52a-4a3d-98fd-a3f8b911d3d9',
    checkedOn: '2026-11-18',
  ),
];
