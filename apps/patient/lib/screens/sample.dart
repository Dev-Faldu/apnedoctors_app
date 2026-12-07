// The sample world every screen fills with until its backend is wired: Priya (22, Ahmedabad), her grandmother Ba (74),
// her brother Rohan (16), and the doctors, places, labs and pharmacies around them. Fictional people; no condition is
// ever named, and every medicine and dose is shown as written by a doctor.

abstract final class Sample {
  static const me = 'Priya';
  static const meFull = 'Priya Sharma';
  static const phone = '+91 98••• ••210';
  static const city = 'Ahmedabad';
  static const today = 'Tuesday, 8 December';

  static const ba = 'Ba';
  static const baFull = 'Kamla Sharma';
  static const rohan = 'Rohan';
  static const mumma = 'Mumma';

  static const doctors = [
    Doc(
      'Dr Anjali Mehta',
      'General medicine',
      'Shalby Hospital',
      '₹500',
      '25–40 min',
      '12 years',
      'Gujarat Medical Council · G-24518',
    ),
    Doc(
      'Dr Rahul Desai',
      'Skin',
      'Sterling Hospital',
      '₹700',
      '10–20 min',
      '9 years',
      'Gujarat Medical Council · G-31207',
    ),
    Doc(
      'Dr Farah Khan',
      'Women’s health',
      'CIMS Hospital',
      '₹800',
      '40–55 min',
      '15 years',
      'Gujarat Medical Council · G-19844',
    ),
    Doc(
      'Dr Vikram Iyer',
      'Bones and joints',
      'Zydus Hospital',
      '₹900',
      '15–25 min',
      '18 years',
      'Gujarat Medical Council · G-11962',
    ),
    Doc(
      'Dr Neha Patel',
      'Children',
      'Rainbow Children’s',
      '₹600',
      '20–30 min',
      '7 years',
      'Gujarat Medical Council · G-40311',
    ),
  ];

  static const places = [
    Place('Shalby Hospital', 'SG Highway', '1.8 km', 'Open till 9 pm', '25–40 min', 6),
    Place('Sterling Hospital', 'Gurukul', '2.6 km', 'Open 24 hours', '10–20 min', 9),
    Place('CIMS Hospital', 'Science City', '4.1 km', 'Open 24 hours', '40–55 min', 12),
    Place('City Clinic', 'Navrangpura', '0.9 km', 'Open till 1 pm', '5–15 min', 2),
  ];

  /// As the doctor wrote them.
  static const meds = [
    Med('Amoxicillin 500', '1 capsule', 'after breakfast and dinner', '5 days', 'Dr Anjali Mehta'),
    Med(
      'Paracetamol 650',
      '1 tablet',
      'only if the fever is over 100°F, at most 3 a day, 6 hours apart',
      'when needed',
      'Dr Anjali Mehta',
    ),
    Med('ORS', '1 sachet in 1 litre of water', 'sip through the day', '3 days', 'Dr Anjali Mehta'),
  ];

  static const labs = ['Neuberg Supratech', 'Sterling Accuris', 'Thyrocare'];
  static const pharmacies = ['Apollo Pharmacy, Vastrapur', 'MedPlus, Bodakdev', 'Jan Aushadhi Kendra, Paldi'];
}

class Doc {
  const Doc(this.name, this.kind, this.place, this.fee, this.wait, this.years, this.council);
  final String name;
  final String kind;
  final String place;
  final String fee;
  final String wait;
  final String years;
  final String council;
}

class Place {
  const Place(this.name, this.area, this.distance, this.open, this.wait, this.doctorsIn);
  final String name;
  final String area;
  final String distance;
  final String open;
  final String wait;
  final int doctorsIn;
}

class Med {
  const Med(this.name, this.amount, this.when, this.howLong, this.by);
  final String name;
  final String amount;
  final String when;
  final String howLong;
  final String by;
}
