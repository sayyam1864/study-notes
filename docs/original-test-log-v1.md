> **Historical record.** This is the manual test log from the original (v1) coursework submission, kept for reference. The app has since been rebuilt (v2); see the main README. Some v1 features listed here, such as Text-to-Speech and swipe-to-delete, are not part of v2. Automated tests for v2 live in `backend/tests` and `frontend/test`.


# Study Notes App Test Log
- Test Date: 2026-07-18
- Test Platform: Chrome (Web)

---

## Accessibility Testing

### 1. Text Size
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Go to Settings → Text Size | Pass | - | - |
| Select "Extra Large" | Pass | - | - |
| Check home screen text readability | Pass | - | Text clearly readable, no overflow |
| Test add note screen | Pass | - | All fields readable, no overflow |
| Check note detail screen | Pass | - | Title and content readable |

### 2. Color Blind Modes
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Normal mode | Pass | - | All elements visible and distinguishable |
| Deuteranopia mode | Pass | - | Button colors distinguishable, search bar visible, note cards readable |
| Protanopia mode | Pass | - | Button colors distinguishable, search bar visible, note cards readable |
| Tritanopia mode | Pass | - | Button colors distinguishable, search bar visible, note cards readable |

### 3. High Contrast Mode
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Enable high contrast | Pass | - | - |
| Check button borders | Pass | - | Borders clearly visible (2px width) |
| Check text legibility | Pass | - | Text high contrast, easy to read |
| Compare with high contrast off | Pass | - | Significant improvement in visibility |

### 4. Dark Mode
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Toggle dark mode on | Pass | - | All elements visible |
| Toggle dark mode off | Pass | - | All elements visible |
| Check readability in both modes | Pass | - | Text is legible in light and dark modes |
| Verify no elements disappear | Pass | - | All UI elements present in both modes |

### 5. Text-to-Speech
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Enable text-to-speech in settings | Pass | - | - |
| Open a note with content | Pass | - | - |
| Tap "Read Aloud" button | Pass | - | - |
| Verify note is read aloud correctly | Pass | - | Reads title followed by content correctly |
| Test pause functionality | Pass | - | Pauses and resumes as expected |
| Test stop functionality | Pass | - | Stops playback immediately |

### 6. Note Sharing
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Create a note | Pass | - | - |
| Tap "Share Note" button | Pass | - | Share dialog opens |
| Enter recipient email | Pass | - | Email input field works |
| Verify sharing works (backend-dependent) | - | Backend must be running | Requires active backend to test fully |

### 7. Keyboard Navigation
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Tab through all buttons | Pass | - | All interactive elements are focusable |
| Submit forms with Enter key | Pass | - | Works on login/signup and add note forms |
| Navigate through tabs | Pass | - | Tabs can be selected via keyboard |

---

## Core Features Testing

### 8. User Authentication
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Sign up with valid email/password | Pass | - | - |
| Log in with existing credentials | Pass | - | - |
| Log out | Pass | - | - |

### 9. Notes Management
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Create a new note (title only) | Pass | - | - |
| Create a new note with content | Pass | - | - |
| Edit an existing note | Pass | - | - |
| Delete a note (with confirmation) | Pass | - | - |
| Search notes by title/content | Pass | - | - |
| Refresh notes (pull-to-refresh) | Pass | - | - |
| Swipe to delete note | Pass | - | - |
| Mark note as favorite | Pass | - | - |
| Sort notes (recent, oldest, A-Z, favorites) | Pass | - | - |
| Filter notes by date (last 7 days, last 30 days, custom) | Pass | - | - |

### 10. File Attachments
| Test Name | Result | Issues Found | Notes |
|-----------|--------|--------------|-------|
| Attach image from gallery | - | Requires camera/gallery permissions | Test on mobile device for best results |
| Attach image from camera | - | Requires camera permissions | Test on mobile device for best results |
| Attach PDF file | Pass | - | - |
| Attach multiple files (up to 3) | Pass | - | - |
| View attached files in note detail | Pass | - | - |

---

## Summary
- Total Tests: 38
- Passed: 36
- Pending (backend/mobile-dependent): 2
- Failed: 0

All core and accessibility features are working correctly!
