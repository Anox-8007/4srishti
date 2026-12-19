# 4Srishti: Learning Paper Generator (Idea Capture)

Status: **idea only, not built yet** (captured 2026-12-19)

## Core Goal
A parent-friendly Android app. The parent uploads photos/PDFs of the child's textbook chapters and sample question papers once. Whenever asked, the app generates two linked, printable PDFs:
1. **Question Paper PDF**: clean, for the child to solve on paper.
2. **Answer Key PDF**: complete solutions, step-by-step workings (math/science), and brief marking notes so the parent can check the paper.

## Out of Scope (Strict MVP)
- No handwritten answer-sheet scanning or camera grading
- No AI handwriting transcription
- No QR code scanning
- No automated score overrides

## Screens & Flow (2-Screen MVP + History)

### 1. Knowledge Vault (Parent Input)
- Upload textbook chapter photos or PDFs, and past sample question papers
- AI auto-detects and suggests **Subject → Chapter → Topic**; the parent taps **Confirm** or adjusts it from a dropdown
- Optional top-level **Grade/Board** tag (e.g. "Grade 4 – CBSE") to keep old years archived
- Each uploaded sample paper's format is saved as a reusable **Style Template** tied to its Subject. The AI pulls the format out of the sample, the parent checks it once, and then it's saved. A template records:
  - **Header:** title, name/date/roll number lines, time allowed, maximum marks
  - **General instructions:** the text and its language
  - **Sections in order:** heading, question type (MCQ, fill in the blanks, true/false, match the following, short answer, long answer, picture-based, and so on), number of questions, marks per question, any internal choice ("Answer any 4")
  - **Numbering style:** for example Q1 / 1. / (a) (b) / i. ii.
  - **Total marks**

### 2. Paper & Answer Key Generator
- **Subject selection:** single-tap chips in a horizontally scrolling row, for 9 subjects: English, Science, Hindi, Social Studies, Bahrain History, Maths, Malayalam, AHPL, GK (General Knowledge). Everything except Hindi and Malayalam is in English. The list is editable in Settings, so subjects can be added, renamed or hidden in later years
- **Chapter selection:** checkboxes under the chosen subject, showing page/concept count and an optional `Needs Review` badge
- **Quick-pick presets:** Latest Chapter, Weak Areas Only, Exam Mix
- **Format (required):** pick one of the sample-paper templates uploaded for that subject. **The paper follows that template exactly:** the same sections, order, question types, question counts, marks, numbering, header and instructions. The total comes from the template, so there's no separate total-marks setting. Only the questions change.
- **No template yet for a subject:** the app won't generate a paper for it and shows "Upload a sample paper for this subject first". There is no built-in default format.
- **Test controls:** difficulty level (Easy / Medium / Hard), which changes only how hard the questions are, never the format
- **Format check:** before the PDFs are made, the app checks Gemini's output against the template (same sections, counts and marks per question; the total matches). If anything is off, it asks Gemini again.
- **Output:** generates and saves the Question Paper PDF and the Answer Key PDF together. The question paper's layout copies the sample (header, section headings, numbering, marks shown beside each question). The answer key uses the same numbering, so each answer lines up with its question.

### 3. History Tab
- Lists every generated paper + answer key pair, labeled by Subject, Chapter and Date, to reopen or reprint
- **1-tap manual status tag** (Easy / Needs Review) on each chapter/paper; the generator uses it to know what to revisit (it feeds the "Weak Areas Only" preset)

## Decisions (2026-12-19)
| Topic | Decision | Notes |
|---|---|---|
| Platforms | Android app + web app (for iOS) | **Flutter** (decided): one codebase builds both the Android app and the web app |
| Budget | **Zero cost** | No paid servers, no paid AI |
| AI service | **Google Gemini API free tier** (decided), called directly from the app with the parent's own free key (from Google AI Studio), entered once in Settings. Build the AI layer so the service can be switched; **Ollama on a home PC comes later** as a free, private option | It reads images and PDFs. There is no server, so nothing to host. The free tier has rate limits (check AI Studio for current numbers), which is fine for a few papers a week. Claude's API has no free tier |
| Storage | **On the device only** | Android: local database + files. Web/iOS: browser storage. Add the web app to the iPhone Home Screen so Safari doesn't clear its data, and offer a manual "Export backup" file |
| PDF output | Generated **on the device** | The syllabus is Grade 4, so the math is simple (arithmetic, fractions, basic shapes, measurement). Plain-text formatting is enough; no LaTeX needed. Simple shapes can be drawn directly; skip complex diagrams |
| Build and hosting | **Public GitHub repository** on the user's account | GitHub Actions builds the Android APK on every push, and you download and install it yourself. GitHub Pages hosts the web app for iPhone. Both are free for public repositories. No secrets go in the code: the Gemini key is entered in the app, and textbooks and papers stay on the device |
| Children | **One child** | No profiles |
| Languages | **English, Hindi, Malayalam** | Gemini can read and write all three. The PDFs need free fonts that support these scripts (Google's Noto Sans Devanagari and Noto Sans Malayalam). Hindi and Malayalam letters join together, and the Flutter PDF library doesn't handle that well, so build each paper as a web page and print it to PDF with the system's print engine, which handles both scripts correctly |

## Still Open
- Nothing. All the main decisions are made.

## Later (after the MVP)
- Ollama on a home PC as a second AI option, switchable in Settings
- Optionally, Tesseract to pull text from textbook photos before they go to the AI (helps smaller local models)
