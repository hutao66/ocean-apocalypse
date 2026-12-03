using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class LaunchWithAI
{
    [STAThread]
    static int Main(string[] args)
    {
        bool selfTest = Array.IndexOf(args, "--self-test") >= 0;
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string gamePath = Path.Combine(root, "海洋末日.exe");
        if (!File.Exists(gamePath))
            return Report("请把启动器和 LocalAI 文件夹放在「海洋末日.exe」旁边。", selfTest);

        string aiRoot = Path.Combine(root, "LocalAI");
        string serverPath = Path.Combine(aiRoot, "runtime", "b12900", "llama-server.exe");
        string modelPath = Path.Combine(aiRoot, "models", "qwen2.5-0.5b-instruct-q4_k_m.gguf");
        string token = Guid.NewGuid().ToString("N") + Guid.NewGuid().ToString("N");
        Process server = null;
        int port = 0;

        try
        {
            if (!File.Exists(serverPath) || !File.Exists(modelPath))
                throw new FileNotFoundException("请重新解压本地 AI 扩展包，确认模型和运行库齐全。");

            port = ReservePort();
            var serverConfig = new ProcessStartInfo(
                serverPath, "--host 127.0.0.1 --port " + port +
                " --model \"" + modelPath + "\" --alias bench-local --ctx-size 2048" +
                " --threads 2 --parallel 1 --n-gpu-layers 0 --no-webui --no-webui-mcp-proxy");
            serverConfig.UseShellExecute = false;
            serverConfig.CreateNoWindow = true;
            serverConfig.WorkingDirectory = Path.GetDirectoryName(serverPath);
            serverConfig.EnvironmentVariables["LLAMA_API_KEY"] = token;
            server = Process.Start(serverConfig);
            AwaitServer(server, port, token);
            if (selfTest)
                CheckInference(port, token);
            try
            {
                return RunGame(gamePath, port, token, selfTest);
            }
            catch (Exception launchError)
            {
                return Report(launchError.Message, selfTest);
            }
        }
        catch (Exception error)
        {
            if (selfTest)
                return Report(error.Message, true);

            MessageBox.Show(error.Message + "\n\n游戏将使用离线规则继续运行。",
                "本地 AI 启动失败", MessageBoxButtons.OK, MessageBoxIcon.Information);
            try
            {
                return RunGame(gamePath, 0, null, false);
            }
            catch (Exception launchError)
            {
                return Report(launchError.Message, false);
            }
        }
        finally
        {
            if (server != null)
            {
                using (server)
                {
                    if (!server.HasExited)
                    {
                        try
                        {
                            server.Kill();
                            server.WaitForExit(3000);
                        }
                        catch (InvalidOperationException)
                        {
                            // The server exited between the check and Kill().
                        }
                    }
                }
            }
        }
    }

    static int ReservePort()
    {
        var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        try
        {
            return ((IPEndPoint)listener.LocalEndpoint).Port;
        }
        finally
        {
            listener.Stop();
        }
    }

    static void AwaitServer(Process server, int port, string token)
    {
        var timer = Stopwatch.StartNew();
        while (timer.Elapsed.TotalSeconds < 45)
        {
            if (server.HasExited)
                throw new InvalidOperationException(
                    "本地推理程序已退出（0x" + server.ExitCode.ToString("X8") +
                    "）。请确认已安装 Microsoft Visual C++ x64 运行库。");
            try
            {
                if (Request(port, "/v1/models", token, null, 1000).Contains("bench-local"))
                    return;
            }
            catch (WebException error)
            {
                if (error.Response != null)
                    error.Response.Dispose();
            }
            Thread.Sleep(250);
        }
        throw new TimeoutException("本地模型在 45 秒内未能就绪。");
    }

    static int RunGame(string gamePath, int port, string token, bool selfTest)
    {
        string arguments = selfTest ? "--headless --quit-after 100" : "";
        var config = new ProcessStartInfo(gamePath, arguments);
        config.WorkingDirectory = Path.GetDirectoryName(gamePath);
        config.UseShellExecute = false;
        if (token != null)
        {
            config.EnvironmentVariables["OCEAN_DOOM_AI_PORT"] = port.ToString();
            config.EnvironmentVariables["OCEAN_DOOM_AI_KEY"] = token;
        }
        else
        {
            config.EnvironmentVariables["OCEAN_DOOM_AI_PORT"] = "0";
            config.EnvironmentVariables.Remove("OCEAN_DOOM_AI_KEY");
        }
        using (var game = Process.Start(config))
        {
            game.WaitForExit();
            return game.ExitCode;
        }
    }

    static void CheckInference(int port, string token)
    {
        try
        {
            Request(port, "/v1/models", null, null, 2000);
            throw new InvalidOperationException("本机模型服务允许无凭据访问。");
        }
        catch (WebException error)
        {
            using (var response = error.Response as HttpWebResponse)
            {
                if (response == null || response.StatusCode != HttpStatusCode.Unauthorized)
                    throw;
            }
        }
        const string input = "{\"model\":\"bench-local\",\"messages\":[{\"role\":\"user\",\"content\":\"Reply OK\"}],\"max_tokens\":8}";
        if (!Request(port, "/v1/chat/completions", token, input, 12000).Contains("\"choices\""))
            throw new InvalidOperationException("本地模型未返回推理结果。");
    }

    static string Request(int port, string path, string token, string payload, int timeout)
    {
        var request = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port + path);
        request.Proxy = null;
        request.AllowAutoRedirect = false;
        request.Timeout = timeout;
        request.ReadWriteTimeout = timeout;
        if (token != null)
            request.Headers[HttpRequestHeader.Authorization] = "Bearer " + token;
        if (payload != null)
        {
            var bytes = Encoding.UTF8.GetBytes(payload);
            request.Method = "POST";
            request.ContentType = "application/json";
            request.ContentLength = bytes.Length;
            using (var output = request.GetRequestStream())
                output.Write(bytes, 0, bytes.Length);
        }
        using (var response = request.GetResponse())
        using (var reader = new StreamReader(response.GetResponseStream()))
            return reader.ReadToEnd();
    }

    static int Report(string message, bool selfTest)
    {
        if (selfTest)
            Console.Error.WriteLine(message);
        else
            MessageBox.Show(message, "海洋末日", MessageBoxButtons.OK, MessageBoxIcon.Error);
        return 1;
    }
}
