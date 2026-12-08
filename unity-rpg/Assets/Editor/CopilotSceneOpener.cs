using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

/// <summary>
/// 一次性场景恢复器：轮询项目根目录下的 .unity-copilot/open-scene.txt，
/// 读到路径就打开该场景，然后删掉这个文件。
///
/// 存在的意义：Unity 测试框架跑完会把当前场景换成临时的 InitTestScene，
/// 测试结束场景被清理后编辑器就停在一个"无标题"的空场景上。
/// 这个脚本让外部工具能把用户原来的场景重新打开，而不用手动点菜单。
/// 不用了直接删掉这个文件即可。
/// </summary>
[InitializeOnLoad]
public static class CopilotSceneOpener
{
    const string FlagRel = ".unity-copilot/open-scene.txt";
    static double _nextCheck;

    static CopilotSceneOpener()
    {
        EditorApplication.update += Tick;
    }

    static void Tick()
    {
        if (EditorApplication.timeSinceStartup < _nextCheck) return;
        _nextCheck = EditorApplication.timeSinceStartup + 1.0;

        try
        {
            string root = Directory.GetParent(Application.dataPath).FullName;
            string flag = Path.Combine(root, FlagRel);
            if (!File.Exists(flag)) return;

            string path = File.ReadAllText(flag).Trim();
            File.Delete(flag);   // 先删，避免重复触发

            if (string.IsNullOrEmpty(path) || !File.Exists(path))
            {
                Debug.LogWarning("[Copilot] 场景文件不存在：" + path);
                return;
            }

            // 当前场景若无未保存修改会直接打开；有修改时 Unity 会正常弹窗询问
            EditorSceneManager.OpenScene(path, OpenSceneMode.Single);
            Debug.Log("[Copilot] 已打开场景：" + path);
        }
        catch (System.Exception e)
        {
            Debug.LogWarning("[Copilot] 打开场景失败：" + e.Message);
        }
    }
}
