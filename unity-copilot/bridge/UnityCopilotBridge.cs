// Unity Copilot 桥接脚本
//
// 作用：把「编辑器自己知道、但从外面看不到」的状态告诉 Unity Copilot：
//   当前场景、选中了哪些对象、是否在 Play、控制台报了什么。
// 没有它，外部应用只能靠截图猜；有了它，建议能直接指到 "Player 挂着的
// PlayerController 在 Update 里对 null 的 target 取 position"。
//
// 安装方式：放到任意 Assets/ 下的 Editor 目录（本应用会写进 Assets/Editor/）。
// 它做三件事，都不改变项目行为：
//   1. 订阅 Application.logMessageReceived，缓存最近 40 条日志
//   2. 每 1.5 秒把状态写成 <项目根>/.unity-copilot/state.json
//   3. 什么都不改：不碰场景、不碰资产、不注册任何运行时组件
//
// 删除这个文件即可完全卸载，不留任何残留（除了 .unity-copilot 目录）。

#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

[InitializeOnLoad]
public static class UnityCopilotBridge
{
    private const string BridgeVersion = "1.0.0";
    private const double WriteIntervalSec = 1.5;
    private const int MaxConsoleEntries = 40;

    private const string RelDir = ".unity-copilot";
    private const string RelFile = ".unity-copilot/state.json";

    private static double _nextWriteAt;
    private static double _playStartedAt = -1;
    private static bool _subscribed;

    private static readonly List<Entry> _console = new List<Entry>(MaxConsoleEntries + 4);

    private struct Entry
    {
        public string level;
        public string message;
        public string frame;
        public double at;
    }

    // 静态构造函数在每次 domain reload 后都会重新执行，
    // 所以 PlayMode 切换导致的 reload 不会让桥接“失忆”。
    static UnityCopilotBridge()
    {
        Subscribe();
        EditorApplication.update -= Tick;
        EditorApplication.update += Tick;
    }

    private static void Subscribe()
    {
        if (_subscribed)
            return;
        Application.logMessageReceived -= OnLog;
        Application.logMessageReceived += OnLog;
        EditorApplication.playModeStateChanged -= OnPlayModeChanged;
        EditorApplication.playModeStateChanged += OnPlayModeChanged;
        _subscribed = true;
    }

    private static void OnPlayModeChanged(PlayModeStateChange state)
    {
        if (state == PlayModeStateChange.EnteredPlayMode)
            _playStartedAt = EditorApplication.timeSinceStartup;
        else if (state == PlayModeStateChange.EnteredEditMode)
            _playStartedAt = -1;
        _nextWriteAt = 0;
    }

    private static void OnLog(string condition, string stackTrace, LogType type)
    {
        Entry e;
        switch (type)
        {
            case LogType.Error:
            case LogType.Exception:
            case LogType.Assert:
                e.level = "error";
                break;
            case LogType.Warning:
                e.level = "warning";
                break;
            default:
                e.level = "log";
                break;
        }

        e.message = (condition ?? string.Empty);
        if (e.message.Length > 400)
            e.message = e.message.Substring(0, 400) + "…";

        e.frame = FirstFrame(stackTrace);
        e.at = EditorApplication.timeSinceStartup;

        // 连续重复的同一条日志压成一条，避免一个循环里的报错把缓存冲光
        if (_console.Count > 0)
        {
            Entry last = _console[_console.Count - 1];
            if (last.level == e.level && last.message == e.message && last.frame == e.frame)
                return;
        }

        _console.Add(e);
        if (_console.Count > MaxConsoleEntries)
            _console.RemoveRange(0, _console.Count - MaxConsoleEntries);
    }

    private static string FirstFrame(string stackTrace)
    {
        if (string.IsNullOrEmpty(stackTrace))
            return string.Empty;

        int nl = stackTrace.IndexOf('\n');
        string first = nl >= 0 ? stackTrace.Substring(0, nl) : stackTrace;
        first = first.Trim();
        if (first.Length == 0)
            return string.Empty;

        // 形如：PlayerController.Update () (at Assets/Scripts/PlayerController.cs:42)
        int at = first.IndexOf("(at ", StringComparison.Ordinal);
        if (at >= 0)
        {
            string loc = first.Substring(at + 4).TrimEnd(')');
            int colon = loc.LastIndexOf(':');
            string method = first.Substring(0, at).Replace(" ()", string.Empty).Trim();
            if (colon > 0)
            {
                string file = loc.Substring(0, colon);
                string line = loc.Substring(colon + 1);
                string shortFile = file;
                int slash = shortFile.LastIndexOf('/');
                if (slash >= 0 && slash < shortFile.Length - 1)
                    shortFile = shortFile.Substring(slash + 1);
                return method + " @ " + shortFile + ":" + line;
            }
            return method + " @ " + loc;
        }

        if (first.Length > 140)
            first = first.Substring(0, 140) + "…";
        return first;
    }

    private static void Tick()
    {
        if (EditorApplication.timeSinceStartup < _nextWriteAt)
            return;
        _nextWriteAt = EditorApplication.timeSinceStartup + WriteIntervalSec;

        // 编译中不写：此刻 AssetDatabase/场景状态都在变动，写出去的是半成品
        if (EditorApplication.isCompiling || EditorApplication.isUpdating)
            return;

        try
        {
            Write();
        }
        catch (Exception)
        {
            // 桥接绝不能影响编辑器。任何异常都吞掉，下个周期再试。
        }
    }

    private static void Write()
    {
        string root = Directory.GetParent(Application.dataPath).FullName;
        string dir = Path.Combine(root, RelDir);
        if (!Directory.Exists(dir))
            Directory.CreateDirectory(dir);

        var sb = new StringBuilder(4096);
        sb.Append('{');
        sb.Append("\"version\":\"").Append(BridgeVersion).Append("\",");
        sb.Append("\"isPlaying\":").Append(EditorApplication.isPlaying ? "true" : "false").Append(',');
        sb.Append("\"isPaused\":").Append(EditorApplication.isPaused ? "true" : "false").Append(',');
        sb.Append("\"isCompiling\":").Append(EditorApplication.isCompiling ? "true" : "false").Append(',');

        double playSec = -1;
        if (EditorApplication.isPlaying && _playStartedAt > 0)
            playSec = EditorApplication.timeSinceStartup - _playStartedAt;
        sb.Append("\"playSeconds\":").Append(playSec < 0 ? "null" : playSec.ToString("F1")).Append(',');

        // 场景
        Scene active = SceneManager.GetActiveScene();
        sb.Append("\"scene\":{");
        sb.Append("\"name\":\"").Append(Esc(active.name)).Append("\",");
        sb.Append("\"path\":\"").Append(Esc(active.path)).Append("\",");
        sb.Append("\"dirty\":").Append(active.isDirty ? "true" : "false");
        sb.Append("},");

        // 选中对象
        sb.Append("\"selection\":[");
        GameObject[] sel = Selection.gameObjects;
        int selCount = Mathf.Min(sel.Length, 6);
        for (int i = 0; i < selCount; i++)
        {
            if (i > 0) sb.Append(',');
            GameObject go = sel[i];
            sb.Append('{');
            sb.Append("\"path\":\"").Append(Esc(PathOf(go))).Append("\",");
            sb.Append("\"active\":").Append(go != null && go.activeInHierarchy ? "true" : "false").Append(',');
            sb.Append("\"components\":[");
            if (go != null)
            {
                Component[] comps = go.GetComponents<Component>();
                int max = Mathf.Min(comps.Length, 12);
                for (int c = 0; c < max; c++)
                {
                    if (c > 0) sb.Append(',');
                    string n = comps[c] != null ? comps[c].GetType().Name : "Missing";
                    sb.Append('"').Append(Esc(n)).Append('"');
                }
            }
            sb.Append("]}");
        }
        sb.Append("],");

        // 控制台
        sb.Append("\"console\":[");
        int start = Mathf.Max(0, _console.Count - 12);
        bool first = true;
        for (int i = start; i < _console.Count; i++)
        {
            Entry e = _console[i];
            if (!first) sb.Append(',');
            first = false;
            sb.Append('{');
            sb.Append("\"level\":\"").Append(e.level).Append("\",");
            sb.Append("\"message\":\"").Append(Esc(e.message)).Append("\",");
            sb.Append("\"frame\":\"").Append(Esc(e.frame)).Append('"');
            sb.Append('}');
        }
        sb.Append("],");

        // 项目信息
        sb.Append("\"project\":{");
        sb.Append("\"name\":\"").Append(Esc(Application.productName)).Append("\",");
        sb.Append("\"unityVersion\":\"").Append(Esc(Application.unityVersion)).Append('"');
        sb.Append("},");
        sb.Append("\"updatedAt\":\"").Append(DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss")).Append('"');
        sb.Append('}');

        // 先写临时文件再替换：外部进程读到半个 JSON 的概率降到最低
        string dst = Path.Combine(root, RelFile);
        string tmp = dst + ".tmp";
        File.WriteAllText(tmp, sb.ToString(), new UTF8Encoding(false));
        if (File.Exists(dst))
            File.Delete(dst);
        File.Move(tmp, dst);
    }

    private static string PathOf(GameObject go)
    {
        if (go == null)
            return "(null)";
        var parts = new List<string>();
        Transform t = go.transform;
        while (t != null)
        {
            parts.Add(t.name);
            t = t.parent;
        }
        parts.Reverse();
        return string.Join("/", parts.ToArray());
    }

    private static string Esc(string s)
    {
        if (string.IsNullOrEmpty(s))
            return string.Empty;
        var sb = new StringBuilder(s.Length + 8);
        foreach (char c in s)
        {
            switch (c)
            {
                case '"': sb.Append("\\\""); break;
                case '\\': sb.Append("\\\\"); break;
                case '\n': sb.Append("\\n"); break;
                case '\r': sb.Append("\\r"); break;
                case '\t': sb.Append("\\t"); break;
                default:
                    if (c < 0x20)
                        sb.Append(' ');
                    else
                        sb.Append(c);
                    break;
            }
        }
        return sb.ToString();
    }

    [MenuItem("Tools/Unity Copilot/打开状态文件位置")]
    private static void RevealState()
    {
        string root = Directory.GetParent(Application.dataPath).FullName;
        string dir = Path.Combine(root, RelDir);
        if (!Directory.Exists(dir))
            Directory.CreateDirectory(dir);
        EditorUtility.RevealInFinder(dir);
    }
}
#endif
