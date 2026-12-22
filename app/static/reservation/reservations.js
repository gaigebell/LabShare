// 实现责任人：唐林
"use strict";

(() => {
  const form = document.querySelector("#booking");
  const fields = form.elements;
  const available = document.querySelector("#availability");
  const lookup = document.querySelector("#lookup");

  // The lab uses UTC+8 regardless of the browser locale.
  const local = new Date(Date.now() + (8 * 60 + 3) * 60000);
  local.setUTCSeconds(0, 0);
  if (local.getUTCHours() === 23) local.setUTCHours(24, 0);
  fields.start_at.value = local.toISOString().slice(0, 16);
  local.setUTCHours(local.getUTCHours() + 1);
  fields.end_at.value = local.toISOString().slice(0, 16);

  function clearResults() {
    fields.instrument_id.replaceChildren(new Option("请先查询可用仪器", ""));
    available.textContent = "";
  }

  const refresh = queueView("/reservations", (item, panel, button, update) => {
    const url = "/reservations/" + item.id;
    if (item.status === "PENDING") {
      panel.append(button("选择技术员", async () => {
        const {items} = await api(url + "/candidates");
        if (!items.length) throw Error("该时段无可排班且资质有效的技术员");
        const select = document.createElement("select");
        select.setAttribute("aria-label", "技术员");
        items.forEach(t => select.add(new Option(t.name + " · " + t.staff_no, t.id)));
        panel.firstChild.replaceWith(select, button("确认分配", async () => {
          await api(url + "/assign", {method: "POST", body: {technician_id: select.value}});
          clearResults();
          await update("#" + item.id + " 已分配");
        }));
      }));
    }
    if (["PENDING", "ASSIGNED"].includes(item.status)) {
      panel.append(button("取消预约", async () => {
        if (!confirm("确认取消预约 #" + item.id + "？")) return;
        await api(url + "/cancel", {method: "POST", body: {}});
        clearResults();
        await update("#" + item.id + " 已取消");
      }));
    }
  }, data => {
    const value = fields.applicant.value;
    fields.applicant.replaceChildren(...data.applicants.map(
      a => new Option(a.name, a.applicant_id + ":" + a.group_id)));
    if (value) fields.applicant.value = value;
  });

  const criteria = [fields.start_at, fields.end_at, fields.sample_count];
  const query = () => new URLSearchParams(criteria.map(field => [field.name, field.value])).toString();
  criteria.forEach(field => field.addEventListener("input", clearResults));
  lookup.onclick = async () => {
    if (!criteria.every(field => field.reportValidity())) return;
    const params = query();
    lookup.disabled = true;
    clearResults();
    try {
      const {items} = await api("/resources?" + params);
      if (query() !== params) return;
      const options = items.filter(i => i.available).map(i => new Option(
        i.asset_no + " · " + i.name + " · 剩余 " + i.remaining_samples + " 个样品", i.id));
      fields.instrument_id.replaceChildren(...options);
      available.textContent = options.length ? "可选 " + options.length + " 台，分配时将重新校验。"
        : "没有可用仪器。" + items.map(i => i.asset_no + " " + i.reason).join("，");
    } catch (error) {
      showError(error);
    } finally {
      lookup.disabled = false;
    }
  };

  form.onsubmit = async event => {
    event.preventDefault();
    const [applicant_id, group_id] = fields.applicant.value.split(":");
    const body = {applicant_id, group_id, instrument_id: fields.instrument_id.value};
    criteria.forEach(field => body[field.name] = field.value);
    event.submitter.disabled = true;
    try {
      const {id, booking_no} = await api("/reservations", {method: "POST", body});
      clearResults();
      await refresh("已创建预约 #" + id + "（" + booking_no + "），请选择技术员完成分配。", 1);
    } catch (error) {
      showError(error);
    } finally {
      event.submitter.disabled = false;
    }
  };
})();
