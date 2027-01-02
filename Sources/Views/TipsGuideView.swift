import SwiftUI

struct TipStepItem: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
}

struct TipGuideTopic: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let colorHex: String
    let badge: String
    let steps: [TipStepItem]
    let proTip: String
}

struct TipsGuideView: View {
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    private var themeAccent: Color {
        currentTheme.color
    }

    private let topics: [TipGuideTopic] = [
        TipGuideTopic(
            id: "quick_entry",
            title: "极速记账技巧",
            subtitle: "计算器键盘、高频备注、再记一笔与小票留底",
            icon: "bolt.fill",
            colorHex: "F59E0B",
            badge: "高频必学",
            steps: [
                TipStepItem(title: "内置 +/- 计算器键盘", detail: "买菜或拼单多件商品时，直接在金额键盘输入 18.5+12+6，右下角变成「=」，点一下自动算好再保存。"),
                TipStepItem(title: "高频备注一键点选", detail: "选好分类后，键盘上方会自动浮现该分类最常写的备注胶囊，点一下即可填入，省去重复打字。"),
                TipStepItem(title: "左滑 / 长按「再记一笔」", detail: "像每天早上的咖啡或地铁，在明细页右滑或长按账单点「再记一笔」，直接复用金额、分类、账户和标签并把日期设为今天。"),
                TipStepItem(title: "附带小票 / 凭证图", detail: "记账页点底部小票按钮可从相册选图，自动压缩至约 100KB 纯本地存放；删账单时会自动清理本地图片。")
            ],
            proTip: "记账页右上角点击「扫描图标」从相册识别支付截图时，还会自动顺手把截图挂成小票，不需要的话点右上角 × 即可移除。"
        ),
        TipGuideTopic(
            id: "auto_ocr",
            title: "快捷指令自动识字记账",
            subtitle: "支持 2 步免截图「屏幕内容记账」与 3 步截屏识字",
            icon: "doc.text.viewfinder",
            colorHex: "2563EB",
            badge: "效率神器",
            steps: [
                TipStepItem(title: "新推荐：2 步免截图「屏幕内容记账」", detail: "在系统「快捷指令」依次添加：① 获取屏幕上的内容（选「文字」· 全部可见）→ ② 轻记账：屏幕内容记账。直接读取界面文字，免截屏且无 OCR 符号误差。"),
                TipStepItem(title: "备选：3 步截屏「文字识别记账」", detail: "依次添加：① 截屏 → ② 从图像提取文本 → ③ 轻记账：文字识别记账，适合兼容老系统或图片类收据。"),
                TipStepItem(title: "精准实付金额 + 自动选账户", detail: "自动截断底部红包/推荐广告，验算「原价 - 优惠 = 实付」锁定真实扣款，并按「交易方式」自动选中你的花呗/支付宝/微信/银行卡账户。"),
                TipStepItem(title: "备注默认留空，按需点「✨ 候选」", detail: "避免把无关文字自动填进备注；需要写备注时，点备注栏右侧的「✨ 候选」按钮即可一键选填识别到的干净商户名。")
            ],
            proTip: "两种快捷指令均纯离线运行、不额外占用 SideStore 侧载 App ID；具体配置步骤可随时在「设置 → 实验室 → 快捷指令自动化」查看。"
        ),
        TipGuideTopic(
            id: "refund_tags",
            title: "退款冲抵与 #标签",
            subtitle: "退货报销不虚增收支，用标签跨分类算总账",
            icon: "arrow.uturn.backward.circle.fill",
            colorHex: "10B981",
            badge: "v1.4 新功能",
            steps: [
                TipStepItem(title: "退货 / 垫付报销用「退款冲抵」", detail: "在明细页右滑、长按或点进任意支出账单，点「退款/报销」填写全额或部分退款金额，并选择退回的资金账户。"),
                TipStepItem(title: "自动按净支出统计", detail: "退款会自动加回对应账户余额，同时月/年统计、预算进度和日历热力图全部按「原金额 - 已退」的净支出计算，不再虚高。"),
                TipStepItem(title: "轻量 #标签替代多账本", detail: "旅游、装修、给对象买礼物横跨多个分类？记账时打上 #云南游 或 #装修，统计页和明细筛选就能一键算出这个场景的总花销。")
            ],
            proTip: "平时不用标签时，统计页会自动隐藏标签汇总模块，保持界面极简不打扰。"
        ),
        TipGuideTopic(
            id: "search_privacy",
            title: "明细检索与隐私保护",
            subtitle: "日历热力图、跨月多条件筛选、小眼睛一键打码",
            icon: "eye.slash.fill",
            colorHex: "6366F1",
            badge: "界面彩蛋",
            steps: [
                TipStepItem(title: "点顶部月份切换日历视图", detail: "明细页正上方「2026年12月 📅」本身就是按钮，点一下立刻切换为月度收支日历热力图，点某天直接看当天账单或补记。"),
                TipStepItem(title: "右上角小眼睛隐藏金额", detail: "在公共场合打开 App 时，点右上角小眼睛图标，明细与资产页金额瞬间变成 ****，再点一次恢复。"),
                TipStepItem(title: "跨月全局多条件筛选", detail: "点搜索栏或汇总卡片右下角「筛选」，可切换「本月 / 全部时间」，并组合筛选收支类型、分类、账户和 #标签，自动汇总筛选后的总笔数与金额。")
            ],
            proTip: "筛选模式下点击任意标签胶囊，可快速聚焦查看该标签的全部跨月流水。"
        ),
        TipGuideTopic(
            id: "assets_import",
            title: "资产管理与微信/支付宝导入",
            subtitle: "账户余额自动联动，一键批量补录历史账单",
            icon: "creditcard.fill",
            colorHex: "0EA5E9",
            badge: "省心对账",
            steps: [
                TipStepItem(title: "资产页管理资金账户", detail: "默认内置微信、支付宝、银行卡 3 个账户，可自由增删银行卡、花呗、理财等；记账选账户后余额自动增减，点账户可随时「校准余额」或发起账户间转账。"),
                TipStepItem(title: "导入微信支付账单（.xlsx / .csv）", detail: "微信 → 我 → 服务 → 钱包 → 账单 → 常见问题 → 下载账单 → 用于个人对账，解压后在轻记账「设置 → 数据与备份 → 导入微信/支付宝账单」选中即可。"),
                TipStepItem(title: "导入支付宝账单（.csv）", detail: "支付宝 → 我的 → 账单 → 右上角「…」→ 开具交易流水证明 → 用于个人对账，拿到 CSV 文件后直接导入，自动兼容 GBK 编码。")
            ],
            proTip: "导入会自动按官方订单号去重、按商户智能归类，且默认不修改你已校准好的当前账户余额，放心补录历史账单！"
        ),
        TipGuideTopic(
            id: "stats_categories",
            title: "年度统计与隐式分类预算",
            subtitle: "全年 12 月走势复盘，分类自定义排序与单分类预算",
            icon: "chart.pie.fill",
            colorHex: "EC4899",
            badge: "复盘神器",
            steps: [
                TipStepItem(title: "按月 / 按年一键切换", detail: "在「统计 → 图表」里切到「按年」，即可查看全年总收支、全年净结余、12 个月消费柱状图、全年分类占比与年度最大 5 笔消费。"),
                TipStepItem(title: "分类管理与自定义排序", detail: "统计页顶部切换到「分类」，可切换「按金额排行 / 自定义顺序」；自定义顺序下点左上角「调序」可拖拽排布，记账页分类网格同步生效。"),
                TipStepItem(title: "不打扰的隐式分类预算", detail: "想单独控制某个分类（比如餐饮或奶茶）每月花销？长按或点进该分类 →「编辑分类」填入月预算即可；留空则完全不显示进度条。")
            ],
            proTip: "统计页里的分类排行条都可以直接点击下钻，查看这个分类下的每一笔明细。"
        ),
        TipGuideTopic(
            id: "backup_sync",
            title: "个性换肤与数据安全",
            subtitle: "双风格主题自由切换、iCloud 云盘同步与双端互通",
            icon: "paintbrush.fill",
            colorHex: "14B8A6",
            badge: "安全与颜值",
            steps: [
                TipStepItem(title: "双风格主题随心切换", detail: "进入「设置 → 个性化 → 外观与主题」，可实时预览并切换「沉浸换肤」（7 套渐变总览卡 + 按钮 + 柔和页底，含高对比阳光黄）或「经典纯色」（4 套极简纯白/深灰风）。"),
                TipStepItem(title: "纯离线存储、零账号零广告", detail: "所有账单、账户和小票图都只保存在你自己的手机本地，无服务器、无追踪、不联网也能 100% 使用。"),
                TipStepItem(title: "iCloud 云盘文件夹自动同步", detail: "进入「设置 → 数据管理 → 数据与备份」，绑定一次系统「文件 → iCloud 云盘」下的文件夹，即可一键静默备份或开启记账后自动更新，巨魔与 SideStore 均可用。"),
                TipStepItem(title: "iOS 与 Android 数据 100% 互通", detail: "导出的 JSON 备份文件双端格式完全统一，iPhone 备份可直接发给安卓版轻记账合并导入（反之亦然）。")
            ],
            proTip: "开启「定期备份提醒」后，如果太久没备份，设置页图标会出现醒目角标提醒你存一份备份。"
        )
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroCard

                VStack(spacing: 12) {
                    ForEach(topics) { topic in
                        NavigationLink {
                            TipGuideDetailView(topic: topic)
                        } label: {
                            topicCard(topic)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(currentTheme.effectivePageBackground(style: themeStyle))
        .navigationTitle("使用提示")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    if themeStyle == .immersive {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(currentTheme.heroGradient)
                            .frame(width: 50, height: 50)
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(currentTheme.buttonColor)
                            .frame(width: 50, height: 50)
                    }
                    Image(systemName: "lightbulb.fill")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(currentTheme.onButtonColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("欢迎使用轻记账")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text("极简外表下藏着不少顺手的小设计，3 分钟带你全部摸透。")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 8) {
                pillBadge(icon: "sparkles", text: "\(topics.count) 组精选技巧")
                pillBadge(icon: "lock.shield", text: "纯离线零广告")
                pillBadge(icon: "arrow.left.arrow.right", text: "iOS / 安卓互通")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func pillBadge(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
            Text(text)
                .font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(themeAccent.opacity(0.11), in: Capsule())
        .foregroundStyle(themeAccent)
    }

    private func topicCard(_ topic: TipGuideTopic) -> some View {
        let color = Color(hex: topic.colorHex)
        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(color.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: topic.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(topic.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                    Text(topic.badge)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(color.opacity(0.14), in: Capsule())
                        .foregroundStyle(color)
                }

                Text(topic.subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct TipGuideDetailView: View {
    @AppStorage("themeColor") private var themeColorRaw: String = ThemeColorOption.blue.rawValue
    @AppStorage("themeStyle") private var themeStyleRaw: String = ThemeStyle.immersive.rawValue
    let topic: TipGuideTopic

    private var themeStyle: ThemeStyle {
        ThemeStyle(rawValue: themeStyleRaw) ?? .immersive
    }

    private var currentTheme: ThemeColorOption {
        ThemeColorOption.resolved(raw: themeColorRaw, style: themeStyle)
    }

    var body: some View {
        let color = Color(hex: topic.colorHex)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Hero header card
                VStack(alignment: .leading, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(color.opacity(0.16))
                            .frame(width: 56, height: 56)
                        Image(systemName: topic.icon)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(color)
                    }

                    Text(topic.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color.primary)

                    Text(topic.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Numbered step cards
                VStack(spacing: 12) {
                    ForEach(Array(topic.steps.enumerated()), id: \.element.id) { idx, step in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(idx + 1)")
                                .font(.caption.weight(.bold))
                                .frame(width: 24, height: 24)
                                .background(color.opacity(0.16), in: Circle())
                                .foregroundStyle(color)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(step.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                Text(step.detail)
                                    .font(.caption)
                                    .foregroundStyle(Color.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }

                // Pro Tip callout
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lightbulb.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color(hex: "F59E0B"))
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("小贴士")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: "D97706"))
                        Text(topic.proTip)
                            .font(.caption)
                            .foregroundStyle(Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: "F59E0B").opacity(0.11), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(currentTheme.effectivePageBackground(style: themeStyle))
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
