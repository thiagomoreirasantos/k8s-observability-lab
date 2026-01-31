using System.Diagnostics;
using Prometheus;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

// Métricas Prometheus
var jobsProcessed = Metrics.CreateCounter("jobs_processed_total", "Total jobs processed",
    new CounterConfiguration { LabelNames = new[] { "service" } });

var jobsFailed = Metrics.CreateCounter("jobs_failed_total", "Total jobs failed",
    new CounterConfiguration { LabelNames = new[] { "service" } });

var jobDuration = Metrics.CreateHistogram("job_duration_seconds", "Job duration in seconds",
    new HistogramConfiguration
    {
        LabelNames = new[] { "service" },
        Buckets = Histogram.ExponentialBuckets(0.01, 2, 10)
    });

// Endpoint de métricas Prometheus
app.MapMetrics();

app.MapGet("/health", () => Results.Ok(new { status = "healthy", timestamp = DateTime.UtcNow }));

// Start background worker
var cts = new CancellationTokenSource();
var workerTask = Task.Run(async () =>
{
    var random = new Random();
    Console.WriteLine("[Worker] Starting job processing loop...");

    while (!cts.Token.IsCancellationRequested)
    {
        var sw = Stopwatch.StartNew();

        try
        {
            // Simulate job processing
            var processingTime = random.Next(100, 500);
            await Task.Delay(processingTime, cts.Token);

            // Simulate occasional failures (10% chance)
            if (random.NextDouble() < 0.1)
            {
                throw new Exception("Simulated job failure");
            }

            sw.Stop();
            jobsProcessed.WithLabels("svc-worker").Inc();
            jobDuration.WithLabels("svc-worker").Observe(sw.Elapsed.TotalSeconds);

            Console.WriteLine($"[Worker] Job completed in {sw.ElapsedMilliseconds}ms");
        }
        catch (OperationCanceledException)
        {
            break;
        }
        catch (Exception ex)
        {
            sw.Stop();
            jobsFailed.WithLabels("svc-worker").Inc();
            jobDuration.WithLabels("svc-worker").Observe(sw.Elapsed.TotalSeconds);
            Console.WriteLine($"[Worker] Job failed: {ex.Message}");
        }

        // Wait before next job
        try
        {
            await Task.Delay(1000, cts.Token);
        }
        catch (OperationCanceledException)
        {
            break;
        }
    }

    Console.WriteLine("[Worker] Shutting down...");
});

app.Lifetime.ApplicationStopping.Register(() =>
{
    cts.Cancel();
    workerTask.Wait(TimeSpan.FromSeconds(5));
});

var port = Environment.GetEnvironmentVariable("PORT") ?? "8081";
app.Run($"http://0.0.0.0:{port}");
