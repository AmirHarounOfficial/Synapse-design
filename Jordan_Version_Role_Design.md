# SchooKeep Jordan: three roles instead of twelve

Agreed design, 2026-12-10. It is based on a reading of the Flutter app (`flutter_app/lib`) and the Laravel API (`backend`) as they are today. The React folder `src/` is the older web prototype and is left out.

## 1. The idea

In Jordan the app has three roles: **nurse**, **parent** and **bus driver**. The nine roles that disappear (physician, principal, vice principal, secretary, teacher, counselor, cafeteria, security, admin) still do work that the remaining processes depend on. Every piece of that work is either

- **moved** to the role that is responsible for it in a Jordanian school without those staff, or
- **dropped** in Jordan, where it exists only because a role exists (for example the cafeteria till), and nothing else depends on it.

The nurse becomes the person who runs SchooKeep for the school: health, students, accounts, alerts and records. The parent gains the steps that confirm or authorise things for their own child. The bus driver gains the transport steps that security and the front office did.

The Jordan version is a separate copy of the code (`D:\work\SchooKeep Jordan`, branch `jordan`), taken from the Saudi version at commit `0f125089`. The Saudi version keeps its twelve roles and is not changed by this work. In the Jordan copy, the screens and server parts of the nine roles are removed, not hidden.

## 2. Who does what in Jordan

### Nurse: health, plus running the app for the school

| Work | Comes from | Notes |
|---|---|---|
| Clinic visits, emergencies, doses, pharmacy stock, documents, allergen records | Nurse (unchanged) | |
| **Check the prescription and release the medication** | Physician | After the parent has authorised it (decision 1) |
| **Clinical escalation**: decide ambulance (911), first aid, call the parent | Physician | The nurse decides; the parent is informed |
| Health reports, signed by the nurse | Nurse + physician co-signature | No co-signature step in Jordan |
| **Student records**: add, edit, import a list, year-end promotion | Secretary, principal | |
| **Accounts**: invite parents, add and deactivate bus drivers | Principal (staff), secretary (parents) | |
| **Messages and announcements** to parents and drivers; answers parents' questions passed on by the assistant | Secretary, principal | |
| **Weather or health advisories** (heat, dust, snow, outbreak) | Principal | Parents and drivers see them |
| **Activity restrictions and exemptions** (for example no sport for two weeks) | Teacher (screens only, no backend today) | Shared with the parent |
| **Wellbeing and bullying reports**: receive, follow up, close | Counselor | Reports come from bus drivers and parents |
| **Send a student home / early dismissal** | Teacher + front office | Tells the parent, and the driver if the child takes the bus |
| Health analytics, clinic readiness, equipment checklist | Principal, vice principal | |
| Audit log, legal documents, school setup, SMS credits | Principal | |
| **Pickup at the school gate**: scan the authorised person's QR, release or refuse | Security | Decision 2 |

### Parent: their own children only

| Work | Comes from | Notes |
|---|---|---|
| Health record, visits, medications and doses of **their own** children | Parent (today every parent can read every student: must be fixed, see 4) | |
| Answer an emergency consent | Parent | The nurse can now start one (missing today) |
| Upload documents, see their review | Parent | |
| **Authorise a medication** and upload the doctor's prescription | Parent consent, physician approval | Decision 1: without it the medication is not given |
| Report a home dose, pause a school dose | Parent (screens exist, nothing is sent today) | Reaches the nurse |
| **Manage who may pick up the child**, with their QR codes | Parent (no backend today) | |
| Track the bus, see boarding and drop-off of **their** child | Parent | |
| **Report bullying or a concern** | Teacher / counselor flow | Goes to the nurse |
| Read advisories, messages and notifications; chat with the school | Parent | Answers come from the nurse instead of the secretary |
| Acknowledge activity restrictions and early dismissals | Teacher | |

### Bus driver: the transport day

| Work | Comes from | Notes |
|---|---|---|
| Route and the list of **their** students | Bus driver (today the first route of the school, not the driver's) | |
| Mark boarded, dropped off, absent | Bus driver | The parent is notified |
| **Hand the child over at the stop**: scan the QR of the authorised person, or record that nobody was there | Security (at the gate) | Decision 2 |
| Receive early dismissals and changes for their students | Front office | From the nurse |
| Report bullying or an incident on the bus | Bus driver | Goes to the nurse, not the counselor |
| Start and finish the route | (missing today) | Lets parents see the trip status |

## 3. What is dropped in Jordan

| Feature | Saudi owner | Why it can go |
|---|---|---|
| Cafeteria till, spending limits, meal records, halal certificates, allergen alerts to the cafeteria | Cafeteria, parent | Decision 3. Allergies stay in the health record and are shown to the nurse and the parent |
| Teacher attendance | Teacher | Mock only today; no other part depends on it |
| Staff permission matrix | Principal | Three fixed roles need no matrix |
| Physician schedule | Physician | |
| After-hours access codes | Principal | Mock only today |
| Teacher clinic referral | Teacher | Fails today anyway; the nurse logs the visit |

## 4. Problems found that the Jordan version must not inherit

These are in the Saudi app as it runs today. They are fixed in the Jordan copy. The Saudi version needs the same fixes separately.

1. **Data of other families.** The server does not link parents to their children. Any signed-in parent can read every student's clinic visits, medications and doses, and change any student's cafeteria limits. Most routes accept any signed-in role.
2. **An API key in the app.** `parent_chatbot_assistant_screen.dart` contains an OpenRouter key that anyone can extract. The key should be revoked and the assistant should go only through the backend.
3. **Hand-offs that exist only on screen.** No notification is ever created by the server; consents cannot be started; authorised persons cannot be added; home-dose reports, pickup denials and early dismissals go nowhere; errors in pickups show as success.
4. **No role check in the app.** Any user can open any role's screens by path; only the landing page depends on the role.
5. **UAE leftovers** in the Saudi app: Arabic privacy text says data is stored in the UAE, AED in wallet errors, +971 numbers, a Dubai map position, a Dubai hospital, "UAE time".

## 5. Decisions (2026-12-10)

1. **Medication.** The parent authorises a medication in the app and uploads the doctor's prescription. The nurse checks the prescription and only then may give it. Without the parent's authorisation, no dose can be recorded; the server enforces this.
2. **Pickup.** The bus driver scans the authorised person's QR when handing the child over at the stop, or records that nobody was there. For children collected at school, the nurse scans at the gate. A refused pickup is recorded and the parent is told.
3. **Cafeteria.** Dropped in Jordan. Allergies stay in the health record.
4. **Separate code.** The Jordan version is its own copy of the code.

Still open: the names of Jordanian laws, regulators and integrations below are my best understanding and need checking by someone who knows the Jordanian rules.

## 6. Jordan settings

Values in the Jordan copy, next to the Saudi ones.

| Setting | Saudi Arabia | Jordan |
|---|---|---|
| Roles | 12 | nurse, parent, bus driver |
| Currency | SAR, 2 decimals | JOD (د.أ / JD), 3 decimals |
| Phone | +966 5X XXX XXXX | +962 7X XXX XXXX |
| National ID | 10 digits, starts with 1 or 2 | Jordanian national number, 10 digits; others by passport or personal number *(to check)* |
| Emergency | 997 ambulance, 998 civil defence, 999 police | 911 for all |
| Time zone | Asia/Riyadh | Asia/Amman |
| Data protection law | Saudi PDPL (SDAIA) | Personal Data Protection Law No. 24 of 2023 *(to check)* |
| Health authority | MOH KSA, CBAHI, SCHS | Ministry of Health; Jordan Medical Council / nursing council licence *(to check)* |
| Education authority | Ministry of Education (KSA) | Ministry of Education (Jordan) |
| Food authority | SFDA | JFDA *(to check)* |
| Digital ID for signing | Nafath | Sanad *(to check)* |
| Places | 14 Saudi regions, Riyadh | 12 governorates, Amman |
| Curriculum | Saudi National | Jordanian National |
| Weather | NCM, sandstorms | Jordan Meteorological Department; heat, dust, snow and storms |
| Hijri dates, Ramadan mode | Always | Optional, on by default |
| Halal labels | Always | Off with the cafeteria |
| App id | com.schookeep.schookeep | com.schookeep.jo *(suggestion)* |

## 7. Order of work

1. Jordan values (6) in app and server; remove the nine roles' screens, routes and seed users.
2. Security fixes that the Jordan version depends on (4.1 to 4.4).
3. Roles: the app shows only the three roles and their screens; the server allows exactly the actions in 2.
4. The missing hand-offs: consents, authorised persons, home-dose and pause, early dismissal, handover at the stop, notifications, messages.
5. The moved screens: student records, accounts, advisories, reports, analytics for the nurse.
6. Tests per role and per hand-off; a check of every screen in both languages.

## 8. Status (2026-12-10)

Built on branch `jordan` (local commits only, nothing pushed):

- Server: three roles, per-role scoping, all hand-offs above, privacy consent record, per-person read
  state for group messages, nurse resets staff and parent passwords. 27 feature tests pass.
- App: role guard; nurse (health, gate, and the School area for running the school), parent
  (per child, onboarding by invitation code), bus driver (route day, QR hand-over at the stop);
  English and Arabic; no mock data; no AI key in the app. `flutter analyze` clean, tests pass.
- Checked in a release web build against the demo server: sign-in for all three roles, the role
  guard, the medication chain (parent approval → prescription → nurse check → active → parent
  notified), parent home and pickup QR screen, driver start of trip and severe-allergy warning,
  switching to Arabic.

Still open:

1. Revoke the OpenRouter key that was embedded in the Saudi app (it is in that app and in git history).
2. Scan a parent's QR code with the nurse or driver scanner on a phone (the QR encoder is new and has
   not been read by a real scanner yet; camera scanning cannot be tested in the web preview).
3. The emergency button shows and copies 911 but cannot dial, and prescriptions cannot be opened in
   another app: both need the `url_launcher` package (a new dependency).
4. Lists load the first 50 items; the repositories accept a page number but the screens do not page yet.
5. Server error messages (validation and refusals) are English only; the app's own fallback messages
   are in both languages.
6. Jordanian law, regulator and service names (section 5) need checking.
7. `lucide_icons` is discontinued upstream; the app uses a patched copy in `flutter_app/packages/`.
