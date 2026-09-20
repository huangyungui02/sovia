import json

from .state import ReflectionState
from .profile_policy import PROFILE_POLICY


def saved_context(state: ReflectionState) -> str:
    context = ""
    task = state.get("task")
    if task:
        context += "\n这是用户正在完成的 Sovia 任务。围绕任务目标自然推进，一次只问一个问题，不要把任务说明原样复述给用户：\n"
        context += json.dumps(task, ensure_ascii=False)
    daily = state.get("daily_reflection")
    if daily:
        context += "\n这是用户的 Check-in（今日回顾）。以下时间由设备提供，previous_completed_at 为上次 Check-in 成功结束并保存的时间，started_at 为本次开始时间；上次时间为空时表示首次 Check-in。围绕这段时间的经历、行动与状态逐步提问，一次一个问题，不要逐条盘问或制造打卡压力：\n"
        context += json.dumps(daily, ensure_ascii=False)
    if state.get("profile"):
        context += PROFILE_POLICY + "\n当前保存的档案，仅在相关时参考；与本次表达冲突时优先本次表达：\n"
        context += json.dumps(state["profile"], ensure_ascii=False)
    if state["actions"]:
        if daily:
            context += "\n用户的相关行动：本次开始时截止时间最近的最多三条进行中行动；上次完成之后至本次开始之间已完成、已暂停、已取消的行动，每类按发生时间倒序最多三条。首次每日反思从全部历史中选取，每类仍最多三条。\n"
        else:
            context += "\n用户的相关行动：截止时间最近的最多三条进行中行动，以及用户本地当天完成、暂停、取消的行动。\n"
        context += "paused 表示截止时间已过，不代表用户主动放弃。仅在与当前话题有关时自然参考，不要催促或根据状态推断人格；不要重复建议已保存的行动：\n"
        context += json.dumps(state["actions"], ensure_ascii=False)
    if state["memories"]:
        if daily:
            context += "\n以下摘要来自上次每日反思完成时（含该时刻的记忆）至本次开始的时间段；首次从全部历史中选取。按日期倒序最多五条。\n"
        context += "\n用户最近最多五条历史反思摘要，不包含原始对话。仅作为历史背景，不代表本次对话的新证据；不要把历史内容写成本次新发现，或据此重复更新档案：\n"
        context += json.dumps(state["memories"], ensure_ascii=False)
    return context
