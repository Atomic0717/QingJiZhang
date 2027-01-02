package com.atomic0717.qingjizhang.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties

private data class AndroidTipStep(val title: String, val detail: String)

private data class AndroidTipTopic(
    val id: String,
    val title: String,
    val subtitle: String,
    val icon: ImageVector,
    val color: Color,
    val badge: String,
    val steps: List<AndroidTipStep>,
    val proTip: String
)

private val androidTipTopics = listOf(
    AndroidTipTopic(
        id = "quick_entry",
        title = "极速记账技巧",
        subtitle = "计算器键盘、高频备注、长按再记一笔与小票留底",
        icon = Icons.Rounded.Bolt,
        color = Color(0xFFF59E0B),
        badge = "高频必学",
        steps = listOf(
            AndroidTipStep("内置 +/- 计算器键盘", "买菜或拼单多件商品时，直接在金额键盘输入 18.5+12+6，右下角变成「=」，点一下自动算好再保存。"),
            AndroidTipStep("高频备注一键点选", "选好分类后，键盘上方会自动浮现该分类最常写的备注胶囊，点一下直接填入，免去重复打字。"),
            AndroidTipStep("长按账单「再记一笔」", "每天早上的咖啡或地铁，在明细页长按该账单选「再记一笔」，直接复用金额、分类、账户和标签并把日期设为今天。"),
            AndroidTipStep("附带小票 / 凭证图", "记账页点「小票」从相册选图，自动压缩至约 100KB 纯本地存放；删账单时自动清理图片不留残留。")
        ),
        proTip = "明细行带小图片图标的账单都附有小票，长按或点进编辑页点缩略图即可全屏查看。"
    ),
    AndroidTipTopic(
        id = "clipboard_parse",
        title = "剪贴板一键识别支付文字",
        subtitle = "智能验算实付金额、自动选账户与「✨ 候选」备注",
        icon = Icons.Rounded.ContentPasteSearch,
        color = Color(0xFF2563EB),
        badge = "效率神器",
        steps = listOf(
            AndroidTipStep("复制支付通知或账单文字", "收到微信/支付宝扣款通知、银行动账短信或订单详情文字时，复制任意一段支付文本。"),
            AndroidTipStep("点记账页右上角识别图标", "打开轻记账点右下角「+」，再点右上角剪贴板识别图标。"),
            AndroidTipStep("自动锁定实付金额与付款账户", "纯离线过滤底部广告与优惠券金额，自动验算「原价 - 优惠 = 实付」，并按「交易方式」自动选中你的花呗/支付宝/微信/银行卡账户。"),
            AndroidTipStep("备注默认留空，按需点「✨ 候选」", "避免把无关广告塞进备注；想写备注时点备注栏右侧的「✨ 候选」按钮即可一键选填识别到的干净商户名。")
        ),
        proTip = "全流程纯本地离线解析，不联网、不上传任何短信或隐私内容。"
    ),
    AndroidTipTopic(
        id = "refund_tags",
        title = "退款冲抵与 #标签",
        subtitle = "退货报销不虚增收支，用标签跨分类算总账",
        icon = Icons.Rounded.Undo,
        color = Color(0xFF10B981),
        badge = "v1.4 新功能",
        steps = listOf(
            AndroidTipStep("退货 / 垫付报销用「退款冲抵」", "在明细页长按或点进任意支出账单，点「退款/报销」填写全额或部分退款，并选择退回的资金账户。"),
            AndroidTipStep("自动按净支出统计", "退款会自动加回对应账户余额，月/年统计、预算进度和日历热力图全部按「原金额 - 已退」净支出算，不再虚高。"),
            AndroidTipStep("轻量 #标签替代多账本", "旅游、装修、给朋友买礼物横跨多个分类？记账时点「#标签」打上 #云南游，统计页与明细筛选一键看该场景总花销。")
        ),
        proTip = "没用过标签时，统计页会自动隐藏标签汇总模块，保持页面极简干净。"
    ),
    AndroidTipTopic(
        id = "search_privacy",
        title = "明细检索与隐私保护",
        subtitle = "日历热力图、跨月多条件筛选、小眼睛一键打码",
        icon = Icons.Rounded.VisibilityOff,
        color = Color(0xFF6366F1),
        badge = "界面彩蛋",
        steps = listOf(
            AndroidTipStep("点顶部月份切换日历视图", "明细页正上方「2026年12月 📅」本身就是按钮，点一下切到月度收支日历热力图，点某天查当天流水或补记。"),
            AndroidTipStep("右上角小眼睛隐藏金额", "在公共场合打开 App 时点右上角小眼睛，明细与资产页金额瞬间变成 ****，再点一次恢复。"),
            AndroidTipStep("跨月全局多条件筛选", "点搜索栏或汇总卡右下角「筛选」，可切换「仅本月 / 全部时间」，并组合筛选收支、分类、账户与 #标签，实时合计笔数和总金额。")
        ),
        proTip = "筛选跨月账单时，日期分组会自动显示完整年月日，查去年消费特别方便。"
    ),
    AndroidTipTopic(
        id = "assets_import",
        title = "资产管理与微信/支付宝导入",
        subtitle = "账户余额自动联动，一键批量补录历史账单",
        icon = Icons.Rounded.AccountBalanceWallet,
        color = Color(0xFF0EA5E9),
        badge = "省心对账",
        steps = listOf(
            AndroidTipStep("资产页管理资金账户", "默认内置微信、支付宝、银行卡 3 个账户，可自由增删银行卡、花呗、理财；记账选账户自动同步余额，点账户可随时校准余额或转账。"),
            AndroidTipStep("导入微信支付账单（.xlsx / .csv）", "微信 → 我 → 服务 → 钱包 → 账单 → 常见问题 → 下载账单 → 用于个人对账，解压后在「设置 → 数据与备份 → 导入微信/支付宝账单」选中即可。"),
            AndroidTipStep("导入支付宝账单（.csv）", "支付宝 → 我的 → 账单 → 右上角「…」→ 开具交易流水证明 → 用于个人对账，下载 CSV 后直接导入，自动兼容 GBK 编码。")
        ),
        proTip = "导入会自动按官方订单号防重、按商户智能归类，且默认不修改你已校准好的当前账户余额！"
    ),
    AndroidTipTopic(
        id = "stats_categories",
        title = "年度统计与隐式分类预算",
        subtitle = "全年 12 月走势复盘，分类自定义排序与单分类预算",
        icon = Icons.Rounded.PieChart,
        color = Color(0xFFEC4899),
        badge = "复盘神器",
        steps = listOf(
            AndroidTipStep("按月 / 按年一键切换", "在「统计 → 图表」切到「按年」，即可查看全年总收支、全年净结余与结余率、12 个月柱状趋势、全年分类占比与年度最大 5 笔消费。"),
            AndroidTipStep("分类管理与自定义排序", "统计页顶部切换到「分类」，可切换「按金额排行 / 自定义顺序」，自定义模式下点上下箭头调整顺序，记账页分类网格同步生效。"),
            AndroidTipStep("不打扰的隐式分类预算", "想单独限制某个分类（如餐饮、奶茶）每月开销？点进该分类 →「编辑分类」填入月预算即可；留空则保持极简不显示进度条。")
        ),
        proTip = "图表里的分类排行和 #标签汇总都可以直接点击下钻查看具体每一笔账单。"
    ),
    AndroidTipTopic(
        id = "backup_sync",
        title = "个性换肤与数据安全",
        subtitle = "双风格主题自由切换、JSON 双端无损互导与备份提醒",
        icon = Icons.Rounded.Palette,
        color = Color(0xFF14B8A6),
        badge = "安全与颜值",
        steps = listOf(
            AndroidTipStep("双风格主题随心切换", "进入「设置 → 个性化 → 外观与主题」，可实时预览并切换「沉浸换肤」（7 套渐变总览卡 + 按钮 + 柔和页底，含高对比阳光黄）或「经典纯色」（4 套极简纯白/深灰风）。"),
            AndroidTipStep("纯离线存储、零账号零广告", "所有账单、账户和小票图都只存在手机本地，无服务器、不联网也能 100% 正常使用。"),
            AndroidTipStep("iOS 与 Android 数据 100% 互通", "在「设置 → 数据管理 → 数据与备份」导出的 JSON 备份文件与 iOS 版轻记账完全通用，两台手机可直接互相导入合并。"),
            AndroidTipStep("定期备份提醒与覆盖升级", "开启定期备份提醒后，超时未备份会在设置图标显示提醒红点；新版 APK 签名固定，后续更新可直接覆盖安装保留全部数据。")
        ),
        proTip = "换手机或重装前顺手导出一份 JSON 备份存进网盘或发到文件传输助手，一辈子不丢账！"
    )
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TipsGuideDialog(onDismiss: () -> Unit) {
    val qingTheme = LocalQingTheme.current
    val accent = qingTheme.accent
    var selectedTopic by remember { mutableStateOf<AndroidTipTopic?>(null) }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Scaffold(
            modifier = Modifier.fillMaxSize(),
            containerColor = MaterialTheme.colorScheme.background,
            topBar = {
                CenterAlignedTopAppBar(
                    colors = TopAppBarDefaults.centerAlignedTopAppBarColors(
                        containerColor = MaterialTheme.colorScheme.background
                    ),
                    navigationIcon = {
                        IconButton(onClick = {
                            if (selectedTopic != null) selectedTopic = null else onDismiss()
                        }) {
                            Icon(
                                imageVector = if (selectedTopic != null) Icons.Rounded.ArrowBack else Icons.Rounded.Close,
                                contentDescription = "返回"
                            )
                        }
                    },
                    title = {
                        Text(
                            text = selectedTopic?.title ?: "使用提示",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                )
            }
        ) { innerPadding ->
            val current = selectedTopic
            if (current == null) {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding)
                        .padding(horizontal = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                    contentPadding = PaddingValues(top = 8.dp, bottom = 28.dp)
                ) {
                    // Hero welcome card
                    item {
                        Surface(
                            shape = RoundedCornerShape(18.dp),
                            color = MaterialTheme.colorScheme.surface
                        ) {
                            Column(
                                modifier = Modifier.fillMaxWidth().padding(16.dp),
                                verticalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(48.dp)
                                            .clip(RoundedCornerShape(14.dp))
                                            .then(
                                                if (qingTheme.isImmersive) Modifier.background(qingTheme.heroGradient)
                                                else Modifier.background(qingTheme.buttonColor)
                                            ),
                                        contentAlignment = Alignment.Center
                                    ) {
                                        Icon(
                                            Icons.Rounded.Lightbulb,
                                            contentDescription = null,
                                            tint = qingTheme.onButtonColor,
                                            modifier = Modifier.size(26.dp)
                                        )
                                    }
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("欢迎使用轻记账", fontSize = 16.sp, fontWeight = FontWeight.Bold)
                                        Spacer(Modifier.height(2.dp))
                                        Text(
                                            "极简外表下藏着不少顺手的小设计，3 分钟带你全部摸透。",
                                            fontSize = 12.sp,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    listOf("${androidTipTopics.size} 组精选技巧", "纯离线零广告", "iOS / 安卓互通").forEach { tag ->
                                        Text(
                                            text = tag,
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = accent,
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(accent.copy(alpha = 0.12f))
                                                .padding(horizontal = 9.dp, vertical = 4.dp)
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Topic list cards
                    items(androidTipTopics, key = { it.id }) { topic ->
                        Surface(
                            shape = RoundedCornerShape(16.dp),
                            color = MaterialTheme.colorScheme.surface,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { selectedTopic = topic }
                        ) {
                            Row(
                                modifier = Modifier.padding(14.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(46.dp)
                                        .clip(RoundedCornerShape(13.dp))
                                        .background(topic.color.copy(alpha = 0.15f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(topic.icon, contentDescription = null, tint = topic.color, modifier = Modifier.size(22.dp))
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(topic.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                        Text(
                                            text = topic.badge,
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = topic.color,
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(topic.color.copy(alpha = 0.14f))
                                                .padding(horizontal = 6.dp, vertical = 2.dp)
                                        )
                                    }
                                    Text(
                                        text = topic.subtitle,
                                        fontSize = 12.sp,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }
                                Icon(
                                    Icons.Rounded.ChevronRight,
                                    contentDescription = null,
                                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.size(18.dp)
                                )
                            }
                        }
                    }
                }
            } else {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding)
                        .padding(horizontal = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                    contentPadding = PaddingValues(top = 8.dp, bottom = 28.dp)
                ) {
                    item {
                        Surface(
                            shape = RoundedCornerShape(18.dp),
                            color = MaterialTheme.colorScheme.surface
                        ) {
                            Column(
                                modifier = Modifier.fillMaxWidth().padding(18.dp),
                                verticalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(54.dp)
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(current.color.copy(alpha = 0.16f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(current.icon, contentDescription = null, tint = current.color, modifier = Modifier.size(28.dp))
                                }
                                Text(current.title, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                                Text(current.subtitle, fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        }
                    }

                    items(current.steps.withIndex().toList(), key = { it.index }) { (idx, step) ->
                        Surface(
                            shape = RoundedCornerShape(14.dp),
                            color = MaterialTheme.colorScheme.surface
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(14.dp),
                                horizontalArrangement = Arrangement.spacedBy(12.dp),
                                verticalAlignment = Alignment.Top
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(24.dp)
                                        .clip(CircleShape)
                                        .background(current.color.copy(alpha = 0.16f)),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text("${idx + 1}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = current.color)
                                }
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text(step.title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                    Text(step.detail, fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                            }
                        }
                    }

                    item {
                        Surface(
                            shape = RoundedCornerShape(14.dp),
                            color = Color(0xFFF59E0B).copy(alpha = 0.12f)
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(14.dp),
                                horizontalArrangement = Arrangement.spacedBy(10.dp),
                                verticalAlignment = Alignment.Top
                            ) {
                                Icon(
                                    Icons.Rounded.Lightbulb,
                                    contentDescription = null,
                                    tint = Color(0xFFF59E0B),
                                    modifier = Modifier.size(18.dp)
                                )
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text("小贴士", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color(0xFFD97706))
                                    Text(current.proTip, fontSize = 12.sp)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
