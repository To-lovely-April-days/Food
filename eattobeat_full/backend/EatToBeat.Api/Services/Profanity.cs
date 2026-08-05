using System.Text.RegularExpressions;

namespace EatToBeat.Api.Services;

/// <summary>评论敏感词过滤：命中即打码（保持长度）。可按需扩充词表。</summary>
public static class Profanity
{
    private static readonly string[] Words =
    {
        "傻逼","傻屄","煞笔","沙比","脑残","智障","废物","垃圾","贱人","婊子","贱货",
        "去死","滚蛋","操你","草你","日你","干你","妈的","他妈","你妈","卧槽","我操","我草",
        "狗东西","狗屎","畜生","王八蛋","白痴","蠢货","死全家","cnm","tmd","nmsl","sb",
        "fuck","shit","bitch","asshole","dick",
    };

    public static bool Contains(string s)
    {
        if (string.IsNullOrEmpty(s)) return false;
        var t = s.ToLowerInvariant();
        return Words.Any(w => t.Contains(w.ToLowerInvariant()));
    }

    public static string Mask(string s)
    {
        if (string.IsNullOrEmpty(s)) return s;
        var r = s;
        foreach (var w in Words)
        {
            if (string.IsNullOrEmpty(w)) continue;
            r = Regex.Replace(r, Regex.Escape(w), new string('*', w.Length), RegexOptions.IgnoreCase);
        }
        return r;
    }
}
