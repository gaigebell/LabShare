// 实现责任人：陈思睿
const monthly = el('month');
const workload = el('workload');
monthly.elements.month.value = local(0).slice(0, 7);
workload.elements.start_at.value = local(0).slice(0, 7) + '-01T00:00';
workload.elements.end_at.value = local(1440).slice(0,10) + 'T00:00';
let chart;
let monthRows = [];
el('chartLibrary').addEventListener('load', drawChart);

function drawChart() {
  chart?.destroy();
  el('chart').hidden = true;
  if (!window.Chart || !monthRows.length) return;
  el('chart').hidden = false;
  chart = new Chart(el('chart'), {
    type: 'bar',
    options: {scales: {y: {beginAtZero: true}}},
    data: {
      labels: monthRows.map(i => i.asset_no),
      datasets: [{
        label: '仪器利用率 (%)',
        data: monthRows.map(i => i.utilization),
        backgroundColor: '#107b77'
      }]
    }
  });
}
handle(monthly, async body => {
  const {items} = await api('/reports/monthly?' + new URLSearchParams(body));
  const summary = items[0];
  el('totals').textContent = '完成 ' + (summary?.total_completed ?? 0) + ' 单　异常 ' +
      (summary?.total_incidents ?? 0) + ' 次　维护 ' + (summary?.total_maintenance ?? 0) + ' 次';
  table('monthly', ['仪器', '完成单数', '实际机时', '可用机时', '利用率', '异常', '维护'],
    items.map(i => [i.asset_no, i.completed_count, hours(i.used_seconds), hours(i.capacity_seconds),
      i.utilization == null ? '—' : Number(i.utilization) + '%', i.incident_count, i.maintenance_count]));
  monthRows = items;
  drawChart();
});
handle(workload, async body => {
  const {items, summary} = await api('/reports/workload?' + new URLSearchParams(body));
  el('summary').textContent = '完成 ' + summary.completed_count + ' 单　实际机时 ' +
      hours(summary.used_seconds) + '　处理 ' + summary.samples + ' 个样品　关联异常 ' + items.length + ' 次';
  table('related', ['仪器', '预约单', '时间', '详情', '状态', '结论'],
    items.map(e => [e.asset_no, e.booking_no, stamp(e.reported_at), e.description, state(e.status), e.resolution]));
});
monthly.requestSubmit();
api('/reports').then(({items}) => {
  options(el('tech'), items, row => row.staff_no + ' · ' + row.name);
  if (items.length) workload.requestSubmit();
}).catch(showError);
