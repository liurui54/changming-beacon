/**
 * 告警处置建议（SOP）：按参数类型给出运维动作，纯本地规则。
 */
export interface SopItem {
  title: string;
  detail: string;
}

export function sopFor(paramKey: string): SopItem[] {
  const items: SopItem[] = [];
  if (paramKey === 'bearing_temp') {
    items.push({ title: '检查润滑', detail: '确认轴承润滑脂/油位、油质，补充或更换异常润滑介质。' });
    items.push({ title: '检查冷却', detail: '清理冷却风道与散热片，确认冷却风扇/水冷回路工作正常。' });
    items.push({ title: '听诊与停机', detail: '听诊轴承异响并测量温升速率，持续上升时降载并安排停机检查。' });
    return items;
  }
  if (paramKey === 'winding_temp') {
    items.push({ title: '核对负载', detail: '核对电机电流与工艺负载，排除长期过载运行。' });
    items.push({ title: '检查散热', detail: '检查电机冷却风机、散热片积尘与通风环境。' });
    items.push({ title: '绝缘检测', detail: '停机后测量绕组绝缘电阻，必要时进行干燥处理。' });
    return items;
  }
  if (paramKey === 'discharge_temp') {
    items.push({ title: '检查冷却器', detail: '检查空压机冷却器散热效果、冷却水流量与进出水温差。' });
    items.push({ title: '检查润滑油', detail: '确认油位与油质，油品劣化时及时更换并清洗油路。' });
    items.push({ title: '通风与滤网', detail: '清理进风滤网与机房通风口，避免环境高温叠加。' });
    return items;
  }
  if (paramKey === 'oil_temp') {
    items.push({ title: '检查油冷却器', detail: '确认油冷却器与温控阀动作正常，排查冷却水侧堵塞。' });
    items.push({ title: '核对油位油质', detail: '油位过低或油品乳化时补充/更换润滑油。' });
    items.push({ title: '降载运行', detail: '温度持续上升时降低负载并观察回油温度。' });
    return items;
  }
  if (paramKey === 'vibration') {
    items.push({ title: '检查轴承', detail: '检查轴承磨损、游隙与润滑状态，必要时更换轴承。' });
    items.push({ title: '检查对中与紧固', detail: '复核联轴器对中、地脚螺栓与减振垫紧固情况。' });
    items.push({ title: '频谱分析', detail: '采集振动频谱，定位不平衡、不对中或松动故障。' });
    return items;
  }
  if (paramKey === 'current') {
    items.push({ title: '核对工况', detail: '核对工艺负载与阀门开度，排除异常超载。' });
    items.push({ title: '电气检查', detail: '检查电源电压、接触器触点与电缆接头温升。' });
    items.push({ title: '机械卡涩', detail: '排查风机/泵体机械卡涩与传动阻力。' });
    return items;
  }
  if (paramKey === 'speed') {
    items.push({ title: '检查传动', detail: '检查皮带张紧度、联轴器与轴承状态。' });
    items.push({ title: '变频器检查', detail: '核对变频器给定频率、反馈信号与故障码。' });
    items.push({ title: '负载复核', detail: '确认负载是否异常升高导致转速跌落。' });
    return items;
  }
  if (paramKey === 'oil_pressure') {
    items.push({ title: '检查油位与吸油', detail: '确认油位、吸油管路与滤网是否堵塞或吸入空气。' });
    items.push({ title: '检查油泵', detail: '检查油泵磨损、安全阀与压力调节阀动作。' });
    items.push({ title: '更换滤芯', detail: '油压持续偏低时更换油滤芯并复查压差。' });
    return items;
  }
  items.push({ title: '复核趋势', detail: '复核该参数近期趋势与正常带，确认是否为真实劣化。' });
  items.push({ title: '现场巡检', detail: '检查相关机械与电气部件，必要时降载并安排检修。' });
  return items;
}