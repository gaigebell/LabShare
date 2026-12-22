// 实现责任人：陈思睿
const el = id => document.getElementById(id);
const local = offset => new Date(Date.now() + (480 + offset) * 60000).toISOString().slice(0, 16);
const stamp = value => value ? value.slice(0, 16).replace('T', ' ') : '—';
const hours = seconds => Number((Number(seconds) / 3600).toFixed(3)) + ' h';
const state = code => ({
  PLANNED: '待维护', ACTIVE: '维护中', DONE: '已结束', CANCELLED: '已撤销',
  OPEN: '未处理', RESOLVED: '已处理', AVAILABLE: '空闲', IN_USE: '使用中',
  FAULT: '异常', MAINTENANCE: '维护中', RETIRED: '已报废'
})[code] ?? code;

function options(select, rows, label) {
  const selected = select.value;
  select.replaceChildren(...rows.map(row => new Option(label(row), row.id)));
  if (rows.some(row => String(row.id) === selected)) select.value = selected;
}

function devices(rows) {
  options(el('device'), rows, d => d.asset_no + ' · ' + d.name + '（' + state(d.status) + '）');
}

function table(id, headings, rows) {
  const target = el(id);
  target.replaceChildren();
  if (!rows.length) {
    target.textContent = '暂无符合条件的记录';
    return;
  }
  const grid = document.createElement('table');
  const header = grid.createTHead().insertRow();
  for (const title of headings) {
    const th = document.createElement('th');
    th.textContent = title;
    header.append(th);
  }
  const body = grid.createTBody();
  for (const row of rows) {
    const tr = body.insertRow();
    for (const value of row) {
      const cell = tr.insertCell();
      cell.append(value ?? '—');
    }
  }
  target.append(grid);
}

function action(title, callback) {
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = title;
  button.onclick = async () => {
    button.disabled = true;
    try { await callback(); } catch (error) { showError(error); }
    finally { button.disabled = false; }
  };
  return button;
}

function handle(form, callback) {
  form.addEventListener('submit', async event => {
    event.preventDefault();
    const button = form.querySelector('button[type=submit]');
    button.disabled = true;
    try { await callback(Object.fromEntries(new FormData(form))); }
    catch (error) { showError(error); }
    finally { button.disabled = false; }
  });
}
