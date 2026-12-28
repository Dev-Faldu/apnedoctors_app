import 'consent.dart' show NoticeSection;

/// The Terms of use: the user agreement the IT Rules, 2021 ask every app like this one to publish (rule 3(1)(a)),
/// with what nobody may post or share (rule 3(1)(b)) in plain words. Shown in the app (Welcome's and the number
/// screen's Terms) and on the web (`site/terms.html`), the same words in both (`test/legal`). A new wording is a new
/// [version], said in the app before it applies. Checked against the laws in docs/legal/india-compliance.md; not legal
/// advice, and a lawyer should read it when one can.
abstract final class Terms {
  static const version = 'terms-v1-2026-12-28';
  static const meta = 'Version 1 · 28\u00A0December 2026';

  static const sections = [
    NoticeSection(
      'Who we are',
      text:
          'ApneDoctors is run by Dev Faldu, Rajkot, Gujarat, India. These terms and the privacy notice are the '
          'agreement between you and us when you use ApneDoctors.',
    ),
    NoticeSection(
      'Not for emergencies',
      text:
          'In an emergency, call 112, or 108 for an ambulance. To talk to someone about how you feel, call '
          'Tele-MANAS on 14416, any time. Never wait for the app in an emergency.',
    ),
    NoticeSection(
      'We are not your doctor',
      points: [
        'ApneDoctors never diagnoses, names conditions, or suggests or doses medicines. Only doctors do.',
        'Doctors on ApneDoctors are independent registered medical practitioners. A person checks each one against '
            'their council’s register before patients can see them. What a doctor advises is that doctor’s own '
            'professional decision.',
        'The assistant helps you use the app. It isn’t medical advice, and it comes only with a paid plan.',
      ],
    ),
    NoticeSection(
      'Pharmacies, labs and other places',
      text:
          'Pharmacies, labs, scan centres, home care agencies, ambulances, blood centres, equipment shops and '
          'hospitals are independent and hold their own licences. They decide what they can fill, test, scan or '
          'provide, and they are responsible for it. We list them by name and distance, never by who pays us.',
    ),
    NoticeSection(
      'Who can use it',
      points: [
        'You must be 13 or older. From 13 to 17, a parent says yes before you chat, post or get medicines.',
        'Use your real name and your own phone number, one account each.',
        'Add someone you manage, like a parent, only with their permission. You act for them as they would want.',
        'Keep your phone and sign-in codes to yourself. Tell us at once if someone else used your account.',
      ],
    ),
    NoticeSection(
      'If you join as a doctor or a partner',
      points: [
        'You hold a valid registration or licence for what you do, and keep it current. We pause you the day it lapses '
            'or a register shows you suspended.',
        'Your care, advice, products and records are yours to stand behind, and you keep what the law makes you keep.',
        'You see a patient’s information only as they share it, and use it only for their care.',
        'No commissions, gifts or fees for referring patients, and no claims you can’t back. We never sell where you '
            'appear.',
      ],
    ),
    NoticeSection(
      'What you must not post or share',
      text: 'Anywhere in ApneDoctors, never share anything that:',
      points: [
        'belongs to someone else and you have no right to share;',
        'is obscene, sexual or harmful to a child, invades someone’s privacy, harasses, or insults anyone for their '
            'gender, religion, caste or race;',
        'is false or misleading, including a cure claimed or a health fact made up;',
        'pretends to be someone else, including a doctor, a hospital or us;',
        'infringes a copyright, trademark or other right;',
        'threatens India’s unity, security or public order, or encourages any crime;',
        'carries a virus or anything that harms a phone or a computer;',
        'or breaks any law in force.',
      ],
    ),
    NoticeSection(
      'What happens if someone does',
      text:
          'We remove it and may put the account on hold, with the reason, and you can appeal once. Where the law asks, '
          'we tell the authorities. Report anything wrong from the app; we never tell anyone who reported it.',
    ),
    NoticeSection(
      'What you add',
      text:
          'What you add stays yours. You let us keep it and show it only to the people you choose. A doctor who posts '
          'a short or an answer lets us show it on ApneDoctors, and can delete it any time.',
    ),
    NoticeSection(
      'Paying',
      text:
          'Today you pay doctors and places directly, where you get care. When paying in the app switches on, you will '
          'see every price and our fee before you pay, and how refunds work. A plan renews until you cancel it, and '
          'cancelling keeps it until the end of what you paid for.',
    ),
    NoticeSection(
      'If something goes wrong',
      text:
          'Write to our grievance officer, Dev Faldu, at dev.faldu@\u200Bapnedoctors.in, or from Profile in the app. We '
          'reply within 24 hours and resolve it within 15 days. You can also go to a consumer commission, or the Data '
          'Protection Board of India about your data.',
    ),
    NoticeSection(
      'Ending',
      text:
          'You can delete your account any time (Profile → Privacy and data). We may stop an account that breaks these '
          'terms or the law, and say why.',
    ),
    NoticeSection(
      'Our responsibility',
      text:
          'We work to keep ApneDoctors running, correct and safe, but we can’t promise it never fails. We are not '
          'responsible for a doctor’s or a partner’s care or products. Nothing here takes away a right you have under '
          'Indian law, including the Consumer Protection Act, 2019.',
    ),
    NoticeSection(
      'The law',
      text:
          'Indian law applies. Courts in Rajkot, Gujarat hear disputes, and you can always go to a consumer commission '
          'where you live.',
    ),
    NoticeSection(
      'Changes',
      text: 'We tell you in the app before these terms change, and show you the new version first.',
    ),
  ];
}
