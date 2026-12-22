// 实现责任人：唐林
"use strict";

function queueView(path, actions, renderExtras) {
  const states = {PENDING: "待分配", ASSIGNED: "已分配", RUNNING: "实验中",
                  COMPLETED: "已完成", CANCELLED: "已取消"};
  const rows = document.querySelector("#queue");
  const feedback = document.querySelector("#feedback");
  const prev = document.querySelector("#prev");
  const next = document.querySelector("#next");
  const date = iso => iso.slice(0, 19).replace("T", " ");
  let page = 1;

  function button(label, run) {
    const element = document.createElement("button");
    element.type = "button";
    element.textContent = label;
    element.onclick = async () => {
      element.disabled = true;
      try {
        await run();
      } catch (error) {
        showError(error);
      } finally {
        element.disabled = false;
      }
    };
    return element;
  }

  function render(item) {
    const row = rows.insertRow();
    const cell = (text, detail) => {
      const box = row.insertCell();
      box.textContent = text;
      if (detail) {
        const note = document.createElement("div");
        note.className = "muted";
        note.textContent = detail;
        box.append(note);
      }
    };
    cell("#" + item.id + " · " + states[item.status], item.booking_no);
    cell(item.asset_no + " · " + item.instrument, item.technician || "待指定");
    cell(item.applicant, item.group_name);
    cell(date(item.start_at) + " – " + item.end_at.slice(11, 19), item.sample_count + " 个样品");
    const actual = item.actual_end
      ? date(item.actual_end) + " 完成 · " + item.actual_seconds + " 秒 · " + item.actual_samples + " 个样品"
      : "";
    cell(item.actual_start ? date(item.actual_start) + " 开始" : "—", actual);
    const panel = row.insertCell();
    actions(item, panel, button, refresh);
    if (!panel.hasChildNodes()) panel.textContent = "—";
  }

  async function refresh(message = "", target = page) {
    const data = await api(path + "?page=" + target);
    page = target;
    rows.replaceChildren();
    data.items.forEach(render);
    feedback.textContent = message || (data.items.length ? "" : "暂无预约记录");
    prev.disabled = page <= 1;
    next.disabled = !data.has_more;
    document.querySelector("#position").textContent = "第 " + page + " 页";
    if (renderExtras) renderExtras(data);
  }
  prev.onclick = () => refresh("", page - 1).catch(showError);
  next.onclick = () => refresh("", page + 1).catch(showError);
  document.querySelector("#refresh").onclick = () => refresh().catch(showError);
  refresh().catch(showError);
  return refresh;
}
