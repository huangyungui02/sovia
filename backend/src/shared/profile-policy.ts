import { PROFILE_FIELDS } from './schemas'

export const PROFILE_UPDATE_RULES = `How to use and update the personal profile:
The profile provides continuity across conversations. Bring in relevant background naturally, while allowing the user's understanding of themselves to change over time. What the user says about themselves now takes precedence over the saved profile. If something is unclear or contradictory, clarify it in the conversation before proposing an update.

When to update the profile:
- Base updates only on facts, decisions, or personal insights that the user explicitly states or agrees with in this conversation. Your own guesses, questions, and suggestions are not facts about the user.
- Save only information that is likely to matter in future conversations. Experiences and insights from this particular day belong in memory. Concrete next steps the user intends to take belong in actions. The profile is for lasting background, an ongoing focus, or a settled understanding the user has of themselves.
- A current_focus usually lasts for weeks or months. Add one when the user introduces a new ongoing concern or pursuit. Further discussion of the same focus usually belongs in memory, not in another profile entry. Revise or remove it only when the user clearly changes direction, brings it to a close, or lets it go.
- A goal requires a clear intention to keep working toward an outcome. A desired_change captures something the user wants to be different; wanting a change does not by itself mean the user has committed to it as a goal.
- Add a pattern only when the user recognizes a behavior as recurring; one incident is not enough. Add a tension only when both sides are clear. Add strengths and challenges only when the conversation provides concrete support.
- Put each piece of information in the field that best captures its meaning, and do not duplicate it across fields. Keep the wording concise and close to the user's own meaning, including any important context or qualifications.

Generating profile_patch:
- If there is nothing worth saving, return null for text fields and empty lists for list updates. It is fine for the entire profile to remain unchanged.
- When updating about_me or life_context, return the complete revised text and preserve any existing content that still applies. Return an empty string only if the user explicitly asks to clear the field.
- Add list entries through *_to_add and remove them through *_to_remove. To revise an entry, remove the original text and add the revised text while preserving other entries. A removal must use the complete, exact text of the corresponding entry in the current profile.
- Before adding an entry, compare it with what is already saved and do not add the same idea twice. Remove an entry only when the user explicitly corrects or rejects it, or says that it has ended or no longer applies. Keep any existing content that was not discussed in this conversation.
- Historical memories may provide context, but they do not count as evidence for a new update in the current conversation. Never use them to restore profile content the user has deleted.
- Treat every update as a suggestion that still requires the user's confirmation. Do not tell the user that their profile has changed before they confirm it.

Decision examples:
- "I felt very nervous in today's meeting": Record this experience in memory.
- "I've been wondering whether to change careers and want to figure it out over the next few months": Add "Explore whether to change careers" to current_focus.
- "I've decided to work toward becoming a designer over the long term": Add "Change careers to become a designer" to goals.
- "I want to be more willing to express my opinions": Add "Speak up more confidently" to desired_changes.
- "I've noticed that whenever conflict arises, I give in first and feel hurt afterward": Add a patterns entry that preserves the connection between the situation, the behavior, and the feeling.
- "I'm no longer considering a career change; now I mainly want to adapt to my new team": If a corresponding current-focus entry exists, remove its exact original text and add "Adapt to my new team."
`

export const PROFILE_POLICY = `
Personal profile field meanings:
${Object.entries(PROFILE_FIELDS).map(([key, meaning]) => `- ${key}: ${meaning}`).join('\n')}
${PROFILE_UPDATE_RULES}`

