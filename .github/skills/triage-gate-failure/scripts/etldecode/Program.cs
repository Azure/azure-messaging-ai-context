using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.Diagnostics.Tracing;
using Microsoft.Diagnostics.Tracing.Parsers;

// usage: etldecode <etl> <fileSubstring> <startUtc> <endUtc> [match]
// Without match: print every event of the processes that logged from a file containing fileSubstring.
// With match: print only events (any process) whose func or content contains match.
class P
{
    static string Get(TraceEvent e, string name)
    {
        int i = Array.IndexOf(e.PayloadNames, name);
        if (i < 0) return "";
        var v = e.PayloadValue(i);
        return v == null ? "" : v.ToString();
    }

    static void Main(string[] a)
    {
        var guid = Guid.Parse("DAD29F36-0A48-4DEF-9D50-8EF9036B92B4");
        DateTime start = DateTime.Parse(a[2]).ToUniversalTime(), end = DateTime.Parse(a[3]).ToUniversalTime();
        string match = a.Length > 4 ? a[4] : null;
        var pids = new HashSet<int>();
        var rows = new List<(DateTime t, int pid, int tid, string lvl, string file, string func, string line, string content)>();
        using (var src = new ETWTraceEventSource(a[0]))
        {
            var parser = new DynamicTraceEventParser(src);
            parser.All += e =>
            {
                if (e.ProviderGuid != guid) return;
                var t = e.TimeStamp.ToUniversalTime();
                if (t < start || t > end) return;
                string file = Get(e, "file");
                string func = Get(e, "func");
                string content = Get(e, "content");
                if (match != null)
                {
                    if (func.IndexOf(match, StringComparison.OrdinalIgnoreCase) < 0 && content.IndexOf(match, StringComparison.OrdinalIgnoreCase) < 0) return;
                }
                else if (file.IndexOf(a[1], StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    pids.Add(e.ProcessID);
                }
                rows.Add((t, e.ProcessID, e.ThreadID, e.Level.ToString(), file, func, Get(e, "line"), content));
            };
            src.Process();
        }
        Console.WriteLine("pids: " + string.Join(",", pids));
        foreach (var r in rows.Where(r => match != null || pids.Contains(r.pid)))
        {
            Console.WriteLine($"{r.t:HH:mm:ss.ffffff} pid={r.pid} tid={r.tid} {r.lvl} {System.IO.Path.GetFileName(r.file)}:{r.line} {r.func} | {r.content}");
        }
    }
}