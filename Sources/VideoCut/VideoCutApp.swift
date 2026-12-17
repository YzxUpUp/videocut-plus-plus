import AppKit
import AVKit
import SwiftUI
import UniformTypeIdentifiers

@main
struct VideoCutApp: App {
    @StateObject private var workspace = Workspace()

    var body: some Scene {
        Window("VideoCut++", id: "editor") {
            Editor(workspace: workspace)
                .frame(minWidth: 960, minHeight: 670)
        }
        .defaultSize(width: 1180, height: 760)
    }
}

private enum AppearanceMode: String, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "明亮"
        case .dark: "黑暗"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private struct Palette {
    static let selection = Color(red: 0.53, green: 0.92, blue: 0.77)

    let canvas: Color
    let panel: Color
    let accent: Color
    let rule: Color
    let emptyPreview: Color
    let warning: Color

    init(_ scheme: ColorScheme) {
        if scheme == .dark {
            canvas = Color(red: 0.072, green: 0.085, blue: 0.094)
            panel = Color(red: 0.108, green: 0.128, blue: 0.137)
            accent = Self.selection
            rule = .white.opacity(0.09)
            emptyPreview = .black.opacity(0.38)
            warning = .orange
        } else {
            canvas = Color(red: 0.94, green: 0.96, blue: 0.96)
            panel = .white
            accent = Color(red: 0.04, green: 0.40, blue: 0.31)
            rule = .black.opacity(0.12)
            emptyPreview = Color(red: 0.89, green: 0.92, blue: 0.92)
            warning = Color(red: 0.59, green: 0.28, blue: 0.06)
        }
    }
}

struct Editor: View {
    @ObservedObject var workspace: Workspace
    @StateObject private var ui = EditorState()
    @AppStorage("appearanceMode") private var appearance = AppearanceMode.system
    @Environment(\.colorScheme) private var colorScheme
    private var palette: Palette { Palette(colorScheme) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(palette.rule)
            HStack(alignment: .top, spacing: 16) {
                stage.frame(maxWidth: .infinity, maxHeight: .infinity)
                sidebar.frame(width: 336)
            }
            .padding(16)
            Divider().overlay(palette.rule)
            footer
        }
        .background(palette.canvas)
        .tint(palette.accent)
        .sheet(isPresented: $workspace.settings) {
            SetupView(workspace: workspace, appearance: $appearance)
                .preferredColorScheme(appearance.colorScheme)
        }
        .sheet(isPresented: $ui.showHistory) {
            HistoryView(workspace: workspace)
                .preferredColorScheme(appearance.colorScheme)
        }
        .sheet(item: $ui.editing) { cut in
            VStack(alignment: .leading, spacing: 16) {
                Text("调整切点").font(.title2.weight(.semibold))
                TextField("原片秒数", text: $ui.seconds).textFieldStyle(.roundedBorder)
                Text("输入原片时间（秒），可使用小数。").foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button("取消") { ui.editing = nil }.keyboardShortcut(.cancelAction)
                    Button("保存") {
                        if let value = Double(ui.seconds) { workspace.changeCut(cut.id, to: value) }
                        ui.editing = nil
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(Double(ui.seconds).map { !$0.isFinite || $0 <= 0.05 || $0 >= workspace.duration - 0.05 ||
                        workspace.cuts.contains(where: { $0.id != cut.id && abs($0.seconds - (Double(ui.seconds) ?? 0)) < 0.05 }) } ?? true)
                }
            }
            .padding(24).frame(width: 330)
            .preferredColorScheme(appearance.colorScheme)
        }
        .alert("处理遇到问题", isPresented: Binding(get: { workspace.error != nil }, set: { value in
            if !value { workspace.error = nil }
        })) {
            Button("好", role: .cancel) { workspace.error = nil }
        } message: { Text(workspace.error ?? "") }
        .onChange(of: workspace.busy) { _, busy in
            if busy { ui.markingMode = nil; ui.drag = nil }
        }
        .preferredColorScheme(appearance.colorScheme)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Label("VideoCut++", systemImage: "film.stack.fill")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(palette.accent)
            HStack(spacing: 8) {
                Image(systemName: "link").foregroundStyle(.secondary)
                TextField("粘贴 B 站、YouTube 或抖音视频链接", text: $workspace.link)
                .textFieldStyle(.plain)
                .onSubmit { if !workspace.busy && !workspace.link.isEmpty { workspace.download() } }
                .accessibilityLabel("视频链接")
            }
            .padding(.horizontal, 11).frame(height: 34)
            .background(palette.canvas, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.rule))
            Button { workspace.download() } label: { Label("下载", systemImage: "arrow.down.circle") }
                .buttonStyle(.borderedProminent)
                .disabled(workspace.busy || workspace.link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button { chooseFile() } label: { Label("打开文件", systemImage: "folder") }
                .disabled(workspace.busy)
            Button { ui.showHistory = true } label: {
                Label("历史", systemImage: "clock.arrow.circlepath")
            }
            .disabled(workspace.busy)
            Button { workspace.settings = true } label: {
                Image(systemName: "gearshape").font(.system(size: 16)).padding(4)
            }.help("设置").accessibilityLabel("设置")
        }
        .controlSize(.large)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(palette.panel)
    }

    private var stage: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "play.rectangle").foregroundStyle(palette.accent)
                Text(workspace.videoTitle ?? "视频预览")
                    .font(.headline).lineLimit(1)
                Spacer()
                if workspace.playable != nil {
                    Text("第 \(workspace.cuts.prefix { $0.seconds <= workspace.currentTime }.count + 1) / \(workspace.cuts.count + 1) 段")
                        .font(.caption.monospacedDigit()).foregroundStyle(palette.accent)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(palette.accent.opacity(0.1), in: Capsule())
                }
                if workspace.repaired != nil {
                    Toggle("查看原片", isOn: $workspace.compareOriginal)
                        .toggleStyle(.switch).controlSize(.small).disabled(workspace.busy || ui.marking)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(workspace.playable == nil ? palette.emptyPreview : .black)
                if workspace.playable != nil {
                    PlayerSurface(player: workspace.player)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    if workspace.fixedBlur != nil && (workspace.maskNeedsUpdate || ui.marking) {
                        GeometryReader { geo in
                            let bounds = videoBounds(in: geo.size)
                            ForEach(Array(workspace.regions.enumerated()), id: \.offset) { i, box in
                                Rectangle().stroke(Palette.selection, lineWidth: 2)
                                    .overlay(Text(String(i+1)).background(.black).foregroundStyle(.white))
                                    .frame(width: bounds.width * (box.right-box.x), height: bounds.height * (box.bottom-box.y))
                                    .position(x: bounds.minX + bounds.width * (box.x+box.right)/2,
                                              y: bounds.minY + bounds.height * (box.y+box.bottom)/2)
                            }
                        }.allowsHitTesting(false)
                    }
                    if ui.marking {
                        GeometryReader { geo in
                            let rect = ui.drag ?? .zero
                            Color.black.opacity(0.04)
                                .contentShape(Rectangle())
                                .gesture(DragGesture(minimumDistance: 2).onChanged { v in
                                    let bounds = videoBounds(in: geo.size)
                                    guard !bounds.isEmpty else { return }
                                    let start = clamp(v.startLocation, to: bounds)
                                    let end = clamp(v.location, to: bounds)
                                    ui.drag = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                                                  width: abs(start.x - end.x), height: abs(start.y - end.y))
                                }.onEnded { _ in
                                    let bounds = videoBounds(in: geo.size)
                                    if let r = ui.drag, !bounds.isEmpty {
                                        let region = CGRect(x: (r.minX - bounds.minX) / bounds.width,
                                                            y: (r.minY - bounds.minY) / bounds.height,
                                                            width: r.width / bounds.width, height: r.height / bounds.height)
                                        switch ui.markingMode {
                                        case .tracking: workspace.addSeed(region)
                                        case .fixed: workspace.setFixedBlur(region)
                                        case nil: break
                                        }
                                    }
                                    ui.drag = nil
                                    ui.markingMode = nil
                                })
                            RoundedRectangle(cornerRadius: 2).fill(Palette.selection.opacity(0.13))
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Palette.selection, lineWidth: 2))
                                .frame(width: rect.width, height: rect.height)
                                .position(x: rect.midX, y: rect.midY)
                                .allowsHitTesting(false)
                        }
                    }
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 35, weight: .medium))
                            .foregroundStyle(palette.accent)
                            .frame(width: 82, height: 82)
                            .background(palette.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 23))
                        Text("开始剪辑").font(.title.weight(.semibold))
                        Text("在顶部粘贴视频链接，或从本机选择视频")
                            .foregroundStyle(.secondary)
                        HStack(spacing: 12) {
                            Button { chooseFile() } label: { Label("打开视频", systemImage: "folder") }
                                .buttonStyle(.borderedProminent)
                            Button { ui.showHistory = true } label: { Label("继续历史任务", systemImage: "clock") }
                        }.controlSize(.large).disabled(workspace.busy).padding(.top, 6)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.rule))
            if workspace.playable != nil {
                VStack(spacing: 6) {
                    GeometryReader { geo in
                        ForEach(workspace.cuts) { cut in
                            Image(systemName: "arrowtriangle.down.fill")
                                .foregroundStyle(palette.accent)
                                .position(x: 8 + (geo.size.width-16)*cut.seconds/max(0.01,workspace.duration), y: 8)
                                .onTapGesture(count: 2) { workspace.audition(cut) }
                                .onTapGesture { workspace.preview(cut) }
                                .gesture(DragGesture(minimumDistance: 3).onEnded { drag in
                                    workspace.changeCut(cut.id, to: cut.seconds + drag.translation.width * workspace.duration / max(1,geo.size.width-16))
                                })
                                .help("拖动调整，双击试看前后 3 秒")
                        }
                    }.frame(height: 16).disabled(workspace.busy || ui.marking)
                    Slider(value: Binding(get: { min(workspace.currentTime, workspace.duration) },
                                          set: { workspace.seek(to: $0) }),
                           in: 0...max(0.01, workspace.duration))
                    .accessibilityLabel("视频进度")
                    HStack {
                        Text(timestamp(workspace.currentTime))
                        Spacer()
                        Text(timestamp(workspace.duration))
                    }.font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 12) {
            Picker("编辑工具", selection: $ui.watermarkTab) {
                Label("分段", systemImage: "scissors").tag(false)
                Label("去水印", systemImage: "wand.and.stars").tag(true)
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).disabled(ui.marking)
            ScrollView {
                if ui.watermarkTab { watermarkPanel } else { segmentPanel }
            }.id(ui.watermarkTab).frame(maxHeight: .infinity)
            exportPanel
        }
    }

    private var segmentPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("视频分段", systemImage: "scissors").font(.headline)
                Spacer()
                if workspace.playable != nil {
                    Text("\(workspace.cuts.count + 1) 段").font(.caption.monospacedDigit()).foregroundStyle(palette.accent)
                }
            }
            HStack {
                Picker("模式", selection: $workspace.mode) {
                    ForEach(Workspace.Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
            }.disabled(workspace.busy || ui.marking)
            HStack {
                Text("每段目标")
                TextField("每段目标时长", text: Binding(
                    get: { workspace.segmentTargetText },
                    set: { workspace.editSegmentTarget($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(width: 60)
                Text("秒")
                    .foregroundStyle(.secondary)
            }
            .disabled(workspace.playable == nil || workspace.busy || ui.marking)
            if workspace.segmentTargetSeconds == nil {
                Text("请输入大于 0 的整数秒。")
                    .font(.caption).foregroundStyle(palette.warning)
            }
            HStack {
                Button {
                    workspace.analyze()
                } label: { Label(workspace.analyzed ? "重新分段" : "开始分段", systemImage: "sparkles") }
                .disabled(workspace.segmentTargetSeconds == nil || workspace.mode == .manual)
                Button {
                    workspace.addCut()
                } label: { Label("添加切点", systemImage: "plus") }
            }
            .disabled(workspace.playable == nil || workspace.busy || ui.marking)
            if workspace.mode == .ai && workspace.analyzed {
                Button("忽略缓存，重新请求 AI") { workspace.analyze(refresh: true) }
                    .buttonStyle(.link).disabled(workspace.busy || ui.marking || workspace.segmentTargetSeconds == nil)
            }
            if workspace.cuts.isEmpty {
                Text(workspace.analyzed ? "当前保留为一段" : "可在播放位置添加切点。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !workspace.cuts.isEmpty {
                Divider()
                Text("切点 · 点击跳转，播放键试看前后 3 秒").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(workspace.cuts.enumerated()), id: \.element.id) { index, cut in
                let start = index == 0 ? 0 : workspace.cuts[index-1].seconds
                let active = workspace.currentTime >= start && workspace.currentTime < cut.seconds
                HStack(alignment: .top, spacing: 8) {
                    Button { workspace.preview(cut) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(timestamp(cut.seconds)) · \(Int((cut.seconds-start).rounded())) 秒").font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(palette.accent)
                            Text(cut.reason).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(9)
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .help("跳转到 \(timestamp(cut.seconds)) 并暂停预览")
                    Button { workspace.audition(cut) } label: { Image(systemName: "play.circle") }
                        .buttonStyle(.borderless).help("试看前后 3 秒").padding(.top, 9)
                    Button {
                        ui.seconds = String(format: "%.3f", cut.seconds)
                        ui.editing = cut
                    } label: { Image(systemName: "pencil") }
                    .buttonStyle(.borderless).help("调整切点").accessibilityLabel("调整切点 \(index + 1)")
                    .padding(.top, 9)
                    Button {
                        workspace.removeCut(cut.id)
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless).help("移除切点").accessibilityLabel("移除切点 \(index + 1)")
                    .padding([.top, .trailing], 9)
                }
                .background(active ? palette.accent.opacity(0.12) : palette.canvas, in: RoundedRectangle(cornerRadius: 8))
                .disabled(workspace.busy || ui.marking)
            }
        }.modifier(Card())

    }

    private var watermarkPanel: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("自动修补", systemImage: "wand.and.stars").font(.headline)
            Text("适用于移动水印，可框选样本辅助跟踪。").font(.caption).foregroundStyle(.secondary)
            HStack {
                Button {
                    workspace.repairAutomatically()
                } label: {
                    Label("自动检测修补", systemImage: "wand.and.stars")
                }
                .disabled(ui.marking)
                if workspace.fixedBlur == nil {
                    Button(ui.markingMode == .tracking ? "取消框选" : "框选跟踪样本") { mark(.tracking) }
                }
            }.disabled(workspace.playable == nil || workspace.busy)
            Divider()
            Label("固定模糊", systemImage: "rectangle.dashed").font(.headline)
            Text("适用于固定角标，支持多个区域和模板。").font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(ui.markingMode == .fixed ? "取消框选" :
                    workspace.fixedBlur == nil ? "手动框选固定模糊…" : "追加模糊区域…") { mark(.fixed) }
                if workspace.fixedBlur != nil {
                    Button("清除模糊") { workspace.clearFixedBlur() }.buttonStyle(.link)
                        .disabled(ui.marking)
                }
            }.disabled(workspace.playable == nil || workspace.busy)
            blurTools.disabled(workspace.busy || ui.marking || workspace.playable == nil)
            if workspace.fixedBlur != nil && workspace.maskNeedsUpdate {
                Button("生成全片模糊预览") { workspace.applyFixedBlur() }
                    .disabled(workspace.busy || ui.marking)
            }
            if ui.marking {
                Text(ui.markingMode == .fixed ? "拖动框选，整段视频都会模糊这个位置。" : "在画面中拖动，框住完整水印。")
                    .font(.caption).foregroundStyle(palette.accent)
            }
            if !workspace.seeds.isEmpty && workspace.fixedBlur == nil {
                HStack {
                    Text("已框选 \(workspace.seeds.count) 处").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("清除框选") { workspace.clearSeeds() }.buttonStyle(.link)
                        .disabled(workspace.busy)
                }
            }
            if workspace.fixedBlur != nil {
                Text(workspace.maskNeedsUpdate ? "导出时应用模糊，可先生成预览" : "已对整段视频应用固定模糊")
                    .font(.caption).foregroundStyle(.secondary)
            } else if let report = workspace.report {
                Text(report.repairedFrames > 0
                     ? "已修补 \(report.repairedFrames) 帧"
                     : "未检测到可靠的水印")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(report.uncertain) { interval in
                    Button {
                        workspace.seek(to: interval.start)
                    } label: {
                        Label("\(timestamp(interval.start))–\(timestamp(interval.end)) 待复核",
                              systemImage: "exclamationmark.circle").font(.caption)
                    }.buttonStyle(.link).disabled(workspace.busy || ui.marking)
                }
            }
        }.modifier(Card())
    }

    private var exportPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("导出范围", selection: $workspace.selection) {
                Text("全部片段").tag(-1)
                ForEach(0..<(workspace.cuts.count+1), id: \.self) { n in
                    Text("仅第 \(n+1) 段").tag(n)
                }
            }.disabled(workspace.busy)
            Toggle("硬件加速编码", isOn: $workspace.hardware).toggleStyle(.switch).controlSize(.small).help("VideoToolbox").disabled(workspace.busy)
            Button {
                chooseExportFolder()
            } label: {
                Label("导出 MP4", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .disabled(workspace.playable == nil || workspace.busy || ui.marking || (workspace.maskNeedsUpdate && workspace.fixedBlur == nil))
            if workspace.maskNeedsUpdate && workspace.fixedBlur == nil {
                Text("水印框已变更，请先重新处理。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let result = workspace.result {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([result])
                } label: { Label("在 Finder 中显示", systemImage: "folder") }
                .buttonStyle(.link)
            }
        }.modifier(Card())
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if workspace.busy {
                ProgressView().controlSize(.small)
                Text(workspace.activity)
                Button("取消") { workspace.cancel() }.controlSize(.small)
            } else {
                Circle().fill(palette.accent).frame(width: 7, height: 7)
                Text(workspace.status)
            }
            Spacer()
            if !workspace.missing.isEmpty {
                Button { workspace.settings = true } label: {
                    Label("缺少 \(workspace.missing.count) 项依赖", systemImage: "exclamationmark.circle")
                }.buttonStyle(.link)
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(palette.panel)
    }

    private var blurTools: some View {
        VStack(alignment: .leading) {
            ForEach(workspace.regions.indices, id: \.self) { i in
                Button("删除区域 \(i+1)") {
                    var boxes = workspace.regions
                    boxes.remove(at: i)
                    workspace.useRegions(boxes)
                }.buttonStyle(.link)
            }
            if workspace.fixedBlur != nil {
                HStack {
                    TextField("模板名", text: $ui.templateName)
                    Button("保存") {
                        workspace.templates[ui.templateName] = workspace.regions
                        ui.templateName = ""
                    }.disabled(ui.templateName.trimmingCharacters(in: .whitespaces).isEmpty || workspace.templates[ui.templateName] != nil)
                }
            }
            if !workspace.templates.isEmpty {
                Menu("模糊模板") {
                    ForEach(workspace.templates.keys.sorted(), id: \.self) { name in
                        Menu(name) {
                            Button("替换当前区域") { if let boxes = workspace.templates[name] { workspace.useRegions(boxes) } }
                            Button("删除模板", role: .destructive) { workspace.templates[name] = nil }
                        }
                    }
                }
            }
        }
    }

    private func chooseFile() {
        let open = NSOpenPanel()
        open.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie,
                                    UTType(filenameExtension: "mkv") ?? .movie,
                                    UTType(filenameExtension: "webm") ?? .movie]
        open.allowsMultipleSelection = false
        if open.runModal() == .OK, let url = open.url { workspace.importVideo(url) }
    }

    private func chooseExportFolder() {
        if let url = workspace.exportFolder ?? selectFolder("导出到此文件夹") {
            workspace.export(to: url)
        }
    }

    private func mark(_ mode: MarkingMode) {
        workspace.player.pause()
        if ui.markingMode != mode && workspace.repaired != nil { workspace.compareOriginal = true }
        ui.markingMode = ui.markingMode == mode ? nil : mode
        ui.drag = nil
    }

    private func videoBounds(in size: CGSize) -> CGRect {
        let pixels = workspace.player.currentItem?.presentationSize ?? .zero
        guard pixels.width > 0, pixels.height > 0 else { return .zero }
        let scale = min(size.width / pixels.width, size.height / pixels.height)
        let width = pixels.width * scale
        let height = pixels.height * scale
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    private func clamp(_ point: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(x: min(rect.maxX, max(rect.minX, point.x)), y: min(rect.maxY, max(rect.minY, point.y)))
    }
}

@MainActor
private func selectFolder(_ prompt: String, initial: URL? = nil) -> URL? {
    let open = NSOpenPanel()
    open.canChooseFiles = false
    open.canChooseDirectories = true
    open.canCreateDirectories = true
    open.directoryURL = initial
    open.prompt = prompt
    return open.runModal() == .OK ? open.url : nil
}

private struct Card: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let palette = Palette(colorScheme)
        content.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.panel, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(palette.rule))
    }
}

private struct PlayerSurface: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .floating
        view.videoGravity = .resizeAspect
        view.showsFullScreenToggleButton = false
        return view
    }
    func updateNSView(_ view: AVPlayerView, context: Context) {
        view.appearance = NSAppearance(named: context.environment.colorScheme == .dark ? .darkAqua : .aqua)
    }
}

private struct HistoryView: View {
    @ObservedObject var workspace: Workspace
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    private var palette: Palette { Palette(colorScheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("处理历史", systemImage: "clock.arrow.circlepath").font(.title2.bold())
                Spacer()
                Button {
                    if let folder = selectFolder("导入此合集", initial: workspace.exportFolder) {
                        importFolder(folder)
                    }
                } label: { Label("导入合集…", systemImage: "folder.badge.plus") }
                .buttonStyle(.borderedProminent)
                .disabled(workspace.busy)
                Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
                    .disabled(workspace.busy)
            }
            if let error = workspace.historyError {
                Text(error).font(.caption).foregroundStyle(palette.warning)
            }
            if workspace.history.isEmpty {
                Text("暂无处理记录。可导入以前导出的 MP4 分段文件夹。")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(workspace.history) { entry in historyRow(entry) }
                    }
                }
            }
        }
        .padding(23)
        .frame(width: 730, height: 450)
        .background(palette.canvas)
        .tint(palette.accent)
        .task { await workspace.refreshHistory() }
        .alert("删除历史记录？", isPresented: Binding(
            get: { workspace.pendingHistoryDeletion != nil },
            set: { if !$0 { workspace.dismissHistoryDeletion() } }
        ), presenting: workspace.pendingHistoryDeletion) { plan in
            Button("取消", role: .cancel) { workspace.dismissHistoryDeletion() }
            Button("永久删除", role: .destructive) { workspace.deleteHistory(plan) }
        } message: { plan in
            Text(plan.message)
        }
    }

    private func historyRow(_ entry: HistoryEntry) -> some View {
        HStack(spacing: 14) {
            Image(systemName: entry.collection == nil ? "film" : "rectangle.stack")
                .font(.title3).foregroundStyle(palette.accent).frame(width: 38, height: 38)
                .background(palette.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.title).font(.headline).lineLimit(1)
                HStack(spacing: 8) {
                    Text(entry.updatedAt.formatted(date: .abbreviated, time: .shortened))
                    if entry.original != nil && !entry.canOpen { Text("原片不可用") }
                    if !entry.exports.isEmpty { Text("\(entry.exports.count) 次导出") }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if entry.original != nil {
                if !entry.canOpen, let link = entry.sourceLink {
                    Button("使用原链接") {
                        workspace.link = link.absoluteString
                        dismiss()
                    }
                } else {
                    Button("打开任务") {
                        dismiss()
                        workspace.restore(entry)
                    }
                    .disabled(!entry.canOpen)
                }
            }
            let folders = (entry.exports.reversed() + [entry.collection].compactMap { $0 })
                .filter { Tools.files.fileExists(atPath: $0.path) }
            if folders.count == 1, let folder = folders.first {
                Button("重新处理合集") { importFolder(folder) }
            } else if folders.count > 1 {
                Menu("重新处理合集") {
                    ForEach(folders, id: \.self) { folder in
                        Button(folder.lastPathComponent) { importFolder(folder) }
                    }
                }
                .fixedSize()
            }
            Button("删除…", role: .destructive) { workspace.prepareHistoryDeletion(entry) }
                .accessibilityLabel("删除\(entry.title)")
        }
        .modifier(Card())
        .disabled(workspace.busy)
    }

    private func importFolder(_ folder: URL) {
        dismiss()
        workspace.importCollection(folder)
    }
}

private struct SetupView: View {
    @ObservedObject var workspace: Workspace
    @Binding var appearance: AppearanceMode
    @StateObject private var ui = SettingsState()
    @Environment(\.colorScheme) private var colorScheme
    private var palette: Palette { Palette(colorScheme) }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label("设置", systemImage: "gearshape").font(.title2.bold())
                Spacer()
                Button("完成") { workspace.settings = false }.keyboardShortcut(.defaultAction)
            }
            Picker("分类", selection: $ui.tab) {
                Text("外观与存储").tag(0)
                Text("AI 服务").tag(1)
                Text("下载与依赖").tag(2)
            }.pickerStyle(.segmented).labelsHidden()
            ScrollView { settingsContent }
        }
        .padding(22).frame(width: 560, height: 520)
        .background(palette.canvas)
        .tint(palette.accent)
        .onAppear(perform: read)
        .onChange(of: workspace.provider) { _, _ in read() }
        .alert("清理下载内容？", isPresented: $ui.confirmCleanup) {
            Button("取消", role: .cancel) {}
            Button("永久清理", role: .destructive) { workspace.clearDownloads() }
        } message: {
            Text("将永久删除应用下载的原片和相关处理文件。清理后无法复原。已导出的 MP4 会保留。")
        }
    }

    private var settingsContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            if ui.tab == 0 {
                Picker("界面外观", selection: $appearance) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .modifier(Card())
                storageSettings
            } else if ui.tab == 1 {
                VStack(alignment: .leading, spacing: 10) {
                    Label("AI 服务", systemImage: "sparkles").font(.headline)
                    Picker("服务商", selection: $workspace.provider) {
                        ForEach(Provider.allCases) { Text($0.name).tag($0) }
                    }.pickerStyle(.segmented)
                    TextField("模型名称", text: $ui.model).textFieldStyle(.roundedBorder)
                    SecureField(ui.keyOnFile ? "已储存 Key，输入可替换" : "API Key", text: $ui.key)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button("保存") { save() }
                        Button("测试连接") { test() }.disabled(ui.testing || !ui.keyOnFile)
                        if ui.keyOnFile { Button("删除 Key", role: .destructive) { save(remove: true) } }
                        if ui.testing { ProgressView().controlSize(.small) }
                    }
                    Text("仅将带时间戳的本地转写和缩略图发送到所选服务。Key 存于 macOS 钥匙串。")
                        .font(.caption).foregroundStyle(.secondary)
                    if !ui.note.isEmpty {
                        Text(ui.note).font(.caption).foregroundStyle(palette.accent).textSelection(.enabled)
                    }
                }.modifier(Card()).disabled(workspace.busy || ui.testing)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    Label("本机依赖", systemImage: "shippingbox").font(.headline)
                    Text(workspace.missing.isEmpty ? "下载、转写和水印组件均已就绪。" : workspace.missing.joined(separator: "、"))
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button("安装依赖") { workspace.install() }.disabled(workspace.busy || workspace.missing.isEmpty)
                        Button("重新检查") { workspace.refreshDependencies() }.disabled(workspace.busy)
                        if workspace.busy {
                            Text(workspace.activity).font(.caption).lineLimit(1)
                            Button("取消") { workspace.cancel() }
                        }
                    }
                }.modifier(Card())
                VStack(alignment: .leading, spacing: 9) {
                    Label("抖音下载", systemImage: "arrow.down.circle").font(.headline)
                    Text("遇到平台要求 Cookie 的提示时，可在本次运行中使用你选择的 Netscape Cookie 文件。")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button(workspace.hasCookies ? "更换 Cookie 文件" : "选择 Cookie 文件") {
                            let open = NSOpenPanel()
                            if open.runModal() == .OK { workspace.useDouyinCookies(open.url) }
                        }
                        if workspace.hasCookies { Button("清除") { workspace.useDouyinCookies(nil) } }
                    }.disabled(workspace.busy)
                }.modifier(Card())
            }
            if let error = workspace.error {
                Text(error).font(.caption).foregroundStyle(palette.warning).textSelection(.enabled)
            }
        }
    }

    private var storageSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("存储位置", systemImage: "externaldrive").font(.headline)
            folderSetting("下载目录", value: $workspace.downloadFolder,
                          fallback: Workspace.jobsRoot.path, resetLabel: "恢复默认")
            Divider()
            folderSetting("MP4 导出目录", value: $workspace.exportFolder,
                          fallback: "每次导出时询问", resetLabel: "改为每次询问")
            Divider()
            HStack {
                Button("清理下载内容…", role: .destructive) { ui.confirmCleanup = true }
                if let status = workspace.cleanupStatus {
                    Text(status).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .modifier(Card())
        .disabled(workspace.busy)
    }

    private func folderSetting(_ title: String, value: Binding<URL?>, fallback: String, resetLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Button("选择…") {
                    if let url = selectFolder("使用此文件夹", initial: value.wrappedValue) {
                        value.wrappedValue = url
                    }
                }
                .accessibilityLabel("选择\(title)")
                if value.wrappedValue != nil {
                    Button(resetLabel) { value.wrappedValue = nil }
                }
            }
            Text(value.wrappedValue?.path ?? fallback)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
    }

    private func read() {
        let provider = workspace.provider
        ui.model = workspace.model(for: provider)
        ui.key = ""
        ui.note = ""
        do { ui.keyOnFile = try !provider.apiKey().isEmpty } catch {
            ui.keyOnFile = false
            ui.note = error.localizedDescription
        }
    }

    private func save(remove: Bool = false) {
        do {
            let provider = workspace.provider
            if remove { try provider.save(key: "") }
            else if !ui.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { try provider.save(key: ui.key) }
            workspace.saveModel(ui.model, for: provider)
            read()
            ui.note = remove ? "已删除 Key" : "设置已保存"
        } catch { ui.note = error.localizedDescription }
    }

    private func test() {
        ui.testing = true
        ui.note = ""
        Task {
            defer { ui.testing = false }
            do {
                try await AIClient.make(workspace.provider, model: ui.model).testConnection()
                ui.note = "连接成功"
            } catch { ui.note = error.localizedDescription }
        }
    }
}

private enum MarkingMode { case tracking, fixed }

private final class EditorState: ObservableObject {
    @Published var watermarkTab = false
    @Published var templateName = ""
    @Published var showHistory = false
    @Published var markingMode: MarkingMode?
    var marking: Bool { markingMode != nil }
    @Published var drag: CGRect?
    @Published var editing: Cut?
    @Published var seconds = ""
}

private final class SettingsState: ObservableObject {
    @Published var tab = 0
    @Published var confirmCleanup = false
    @Published var model = ""
    @Published var key = ""
    @Published var keyOnFile = false
    @Published var note = ""
    @Published var testing = false
}
