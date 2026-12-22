// 实现责任人：钟启隽
const byId = id => document.getElementById(id);
const statusName = {AVAILABLE:"空闲",FAULT:"异常",MAINTENANCE:"维护中",IN_USE:"使用中",RETIRED:"已报废"};
function fillTable(id, titles, rows) {
  const table = document.createElement("table");
  const head = table.createTHead().insertRow();
  for (const title of titles) head.appendChild(document.createElement("th")).textContent = title;
  const body = table.createTBody();
  for (const data of rows) {
    const row = body.insertRow();
    for (const cell of data) row.insertCell().append(cell);
  }
  byId(id).replaceChildren(rows.length ? table : "暂无记录");
}
function actions(form, row) {
  const group = document.createElement("div");
  const edit = document.createElement("button");
  const renewal = form.id === "qualifications";
  edit.textContent = renewal ? "续期" : "编辑";
  edit.onclick = () => {
    form.reset();
    form.dataset.key = row.id;
    for (const input of form.elements) {
      if (input.name && input.name in row) input.value = row[input.name];
    }
    if (form.elements.hours) form.elements.hours.value = row.daily_limit_seconds / 3600;
    form.querySelector("button").textContent = renewal ? "确认续期" : "保存修改";
    form.scrollIntoView({block:"center"});
    form.elements[0].focus();
  };
  group.append(edit);
  if (!renewal) {
    const remove = document.createElement("button");
    remove.textContent = form.id === "instruments" ? "报废" : "停用";
    remove.onclick = async () => {
      if (!confirm("确定" + remove.textContent + "「" + row.name + "」？历史记录将保留。")) return;
      try {
        await api("/master-data/" + form.id + "/" + row.id + "/retire", {method:"POST"});
        location.reload();
      } catch (e) { showError(e); }
    };
    group.append(remove);
  }
  return group;
}
async function loadRecords() {
  const {technicians, instruments, categories} = await api("/master-data");
  const category = document.querySelector("[name=category_id]");
  category.replaceChildren(...categories.map(c => new Option(c.name,c.id)));
  for (const form of document.forms) {
    const submit = form.querySelector("button");
    const label = submit.textContent;
    form.onreset = () => { delete form.dataset.key; submit.textContent = label; };
    form.onsubmit = async event => {
      event.preventDefault();
      const key = form.dataset.key;
      const url = form.id === "qualifications" ? "/qualifications" : "/master-data/" + form.id;
      const body = Object.fromEntries(new FormData(form));
      if (body.hours) body.daily_limit_seconds = Math.round(3600 * body.hours);
      try {
        await api(url + (key ? "/" + key : ""), {method:key ? "PATCH" : "POST",body});
        location.reload();
      } catch (e) { showError(e); }
    };
  }
  if (byId("instruments")) {
    fillTable("instrumentsTable",["编号","名称","类别","开放时段","日限（小时 / 样品）","状态","操作"],
      instruments.map(i=>[i.asset_no,i.name,categories.find(c=>c.id===i.category_id)?.name || "—",
        i.open_time + " – " + i.close_time,i.daily_limit_seconds/3600+" / "+i.daily_sample_limit,
        statusName[i.status],i.status==="AVAILABLE"?actions(byId("instruments"),i):"—"]));
    fillTable("techniciansTable",["工号","姓名","联系方式","状态","操作"],
      technicians.map(t=>[t.staff_no,t.name,t.contact,t.is_active?"在岗":"停用",
        t.is_active?actions(byId("technicians"),t):"—"]));
    return;
  }
  const {items,history} = await api("/qualifications");
  const form = byId("qualifications");
  const filter = byId("filter");
  filter.add(new Option("全部技术员",""));
  for (const t of technicians) {
    filter.add(new Option(t.staff_no+" "+t.name,t.id));
    if (t.is_active) form.elements.technician_id.add(new Option(t.staff_no+" "+t.name,t.id));
  }
  function refresh() {
    const filtered = items.filter(q=>(!filter.value || String(q.technician_id)===filter.value)
      && (!byId("soon").value || q.expiring));
    fillTable("qualificationsTable",["姓名","类别","等级","取得","到期","状态","操作"],
      filtered.map(q=>[q.name,q.category,q.grade,q.valid_from.replace("T"," "),q.valid_until.replace("T"," "),
        q.expired?"已过期":q.expiring?"即将到期":"有效",
        technicians.some(t=>t.id===q.technician_id && t.is_active)?actions(form,q):"已停用"]));
  }
  filter.onchange = byId("soon").onchange = refresh;
  refresh();
  fillTable("history",["姓名","类别","原等级","原到期时间","变更时间"],history.map(h=>{
    const old = JSON.parse(h.old_data);
    return [h.name,h.category,old.grade,old.valid_until,new Date(h.changed_at).toISOString().slice(0,19).replace("T"," ")];
  }));
}
loadRecords().catch(showError);
