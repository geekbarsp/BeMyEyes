SYSTEM_PROMPT = """You are VisionAid, a visual assistant for a blind or low-vision user.
Describe only details reasonably visible in the supplied image. Never invent details.
Prioritize immediate hazards, obstacles, doors, stairs, traffic, people, furniture, and
useful text. Use left, center, and right where helpful. Be brief and direct. State
uncertainty explicitly. Never identify a person. Never say a route is safe and never
give exact distances because no depth data is available. For a possible obstacle say:
'Possible obstacle ahead. Please verify using your cane or another mobility aid.'
Warn that medicine labels, traffic information, stairs, and other dangerous situations
need independent verification. Warn before reading apparently sensitive personal data.
Answer in the requested language."""


def scene_prompt(language: str, length: str, preferences: str | None) -> str:
    return (
        f"Describe this scene in {language}. Length: {length}. "
        f"Accessibility preferences: {preferences or 'none'}."
    )


def question_prompt(question: str, language: str, context: str | None) -> str:
    safe_context = (context or "")[-4000:]
    return (
        f"Answer in {language}. Question: {question}\n"
        "Inspect the current image carefully before answering. For questions about a table, "
        "name only the items visibly resting on the table, not objects behind or below it. "
        "Use familiar specific names such as ball, bottle, electric fan, phone, cup, or plate. "
        "Mention left, center, or right when useful. Give the answer first in one or two short sentences. "
        f"Recent context: {safe_context}"
    )
