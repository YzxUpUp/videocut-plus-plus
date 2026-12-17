# VideoCut++

[简体中文](#简体中文) · [English](#english) · [下载 / Download](https://github.com/YzxUpUp/videocut-plus-plus/releases/latest)

## 简体中文

适用于 Apple Silicon Mac 的视频剪辑工具，要求 macOS 14 或更新版本。下载并解压后打开 `VideoCut++.app`，可粘贴 B 站、YouTube 或抖音链接，也可打开本地视频。[下载最新版](https://github.com/YzxUpUp/videocut-plus-plus/releases/latest)

1. 打开右上角设置，选择 OpenAI GPT 或智谱 GLM，填写并保存 API Key，再点「测试连接」。设置页会显示本机依赖状态，也可在「界面外观」切换明亮、黑暗或跟随系统。默认跟随系统。
2. 粘贴链接后点「下载视频」，或打开本地视频。载入后设置每段的目标时长，选择模式后点「开始分段」。去水印时，可选「自动检测修补」或「手动框选固定模糊…」。
3. 点击切点，进度条和预览画面会跳到对应时间并暂停。可手动增加、调整或移除切点。用「查看原片」对照修补结果。遇到待复核区间，跳转后框选原片中的水印，再重新处理。
4. 点「导出 MP4」。设置了导出目录时直接导出，否则会询问文件夹。每次导出创建独立目录，片段按编号排列。

每段默认目标为 60 秒，实际时长由内容边界决定。原片默认保存在 `~/Library/Application Support/VideoCut++/Jobs` 下的任务子目录。可在「设置 → 存储位置」更改下载和 MP4 导出目录，当前文件保留在原位置。分析会向你选择的服务发送缩略图、时间点及本地转写，水印修补和剪辑在本机执行。压住主体或大面积移动的水印可能留下修补痕迹。

对于位置固定的水印，点「手动框选固定模糊…」后拖出区域。可追加多个区域并保存为模板。可选生成全片预览，或直接导出全部或指定片段。固定模糊在导出时直接应用于原画面。支持可选的 VideoToolbox 硬件编码。

AI 智能模式按任务和模型缓存已完成的分析窗口。转写和抽帧保存在任务目录。修改秒数后重新分段可复用结果。另有本地智能（转场与语音停顿）、固定时长和手动模式，无需 API。拖动时间轴标记调整切点，双击试看前后各 3 秒。

抖音有时会要求较新的 Cookie。遇到此提示时，可在设置中选取你自己的 Netscape 格式 Cookie 文件。应用仅临时复制抖音域名的记录供下载使用。也可直接导入已有视频。

「设置 → 存储位置 → 清理下载内容」会永久删除应用记录的下载原片和相关处理文件，并保留已导出的 MP4。清理前会提示确认，清理后无法复原。

### 历史与合集

点顶栏「历史」可打开已保存的任务，继续调整切点或水印框。历史会记录每次导出的分段目录，可选择「重新处理合集」打开这些 MP4。清理下载后，只要导出的文件还在，就可以继续用合集重新处理。

旧版已经导出的分段，可通过「历史 → 导入合集…」选择直接包含 `01.mp4`、`02.mp4` 等文件的目录。应用按文件名的数字顺序合并到工作目录，并把原分段边界放到切点列表。随后可重新 AI 分析、处理水印或导出。导入过程中会保留输入文件。

历史条目的「删除…」会先显示关联文件的位置。确认「永久删除」后，应用会移除这条记录及其下载原片、处理缓存和导出的分段。删除后无法恢复。外部导入的源文件以及其他历史任务仍引用的文件会保留。

## English

VideoCut++ is a video editor for Apple Silicon Macs running macOS 14 or later. Download and unzip the app, then open `VideoCut++.app`. Paste a Bilibili, YouTube, or Douyin link, or open a local video. [Download the latest release](https://github.com/YzxUpUp/videocut-plus-plus/releases/latest)

1. Open Settings, choose OpenAI GPT or Zhipu GLM, save your API key, and click Test Connection («测试连接»). Settings shows which local dependencies are installed. Under Appearance («界面外观»), choose Light, Dark, or Follow System. Follow System is the default.
2. Paste a link and click Download Video («下载视频»), or open a local video. After it loads, set the target segment length, choose a mode and click Start («开始分段»). To handle watermarks, choose Detect and Repair («自动检测修补») or Select Fixed Blur («手动框选固定模糊…»).
3. Click a cut point to jump to that moment and pause the preview. You can add, move, or remove cut points. Use View Original («查看原片») to compare the repair with the source. If a section needs review, jump to it, draw a box around the watermark on the original, and rerun the repair.
4. Click Export MP4 («导出 MP4»). The app uses your configured export folder or asks where to save the files. Each export creates its own folder with numbered clips.

The default target is 60 seconds per segment. Actual lengths depend on where the content naturally breaks. Downloads are saved in per-task folders under `~/Library/Application Support/VideoCut++/Jobs` by default. In Settings → Storage («存储位置»), you can change the download and MP4 export folders. Existing files stay where they are.

AI analysis sends thumbnails, timestamps, and a locally generated transcript to the provider you select. Watermark repair and video editing run on your Mac. Repair may leave visible traces when a large or moving watermark covers the subject.

For a watermark that stays in the same place, click Select Fixed Blur («手动框选固定模糊…») and draw a box. Add more boxes and save them as a template. Optionally render a preview or export all clips or a single clip directly with blur applied to the source. VideoToolbox encoding is optional.

AI mode caches completed windows per job and model. Transcripts and frames stay in the job directory. Change the duration and rerun segmentation to reuse results. Local (scene changes and speech pauses), fixed and manual modes need no API. Drag timeline markers to adjust cuts or double-click to review three seconds on either side.

Douyin sometimes requires a fresh cookie. You can select your own Netscape-format cookie file in Settings. The app temporarily copies only the Douyin entries for the download. You can also open a local video.

In Settings → Storage, Clear Downloads («清理下载内容») permanently removes downloads tracked by the app and their processing files. It asks for confirmation and keeps exported MP4s. Deleted files cannot be restored.

### History and collections

Click History («历史») in the toolbar to reopen saved tasks and continue editing cut points or watermark boxes. History keeps a link to each export folder. Select Reprocess Collection («重新处理合集») to work with those MP4s again. Exported collections can be reprocessed after their downloads have been cleared.

To import an older export, choose History → Import Collection («导入合集…») and select the folder containing files such as `01.mp4` and `02.mp4`. The app combines them in numeric filename order in its working folder and adds cut points at the original segment boundaries. You can run AI analysis, repair watermarks, or export again. The input files are preserved.

Select Delete («删除…») on a history entry to review the affected file locations. Confirming permanent deletion removes the record, its downloaded source, processing files, and exported segments. This cannot be undone. Files imported from outside the app and files referenced by other history entries are preserved.

## 本地构建和检查 / Build and checks

```sh
bash Tools/setup.sh
bash Tools/build-app.sh
bash Tools/check.sh
VIDEOCUT_TEST_MEDIA=/absolute/path/to/video.mp4 bash Tools/check.sh
"$HOME/Library/Application Support/VideoCut++/venv/bin/python" Tools/check-watermark.py
```
