using System.Diagnostics;
using Prometheus;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

// Métricas Prometheus
var requestCounter = Metrics.CreateCounter("http_requests_total", "Total HTTP requests",
    new CounterConfiguration
    {
        LabelNames = new[] { "service", "route", "method", "status" }
    });

var requestDuration = Metrics.CreateHistogram("http_request_duration_seconds", "HTTP request duration in seconds",
    new HistogramConfiguration
    {
        LabelNames = new[] { "service", "route", "method" },
        Buckets = Histogram.ExponentialBuckets(0.001, 2, 16)
    });

// Middleware para métricas
app.Use(async (context, next) =>
{
    var sw = Stopwatch.StartNew();
    await next();
    sw.Stop();

    var route = context.Request.Path.Value ?? "/";
    var method = context.Request.Method;
    var status = context.Response.StatusCode.ToString();

    requestCounter.WithLabels("svc-api", route, method, status).Inc();
    requestDuration.WithLabels("svc-api", route, method).Observe(sw.Elapsed.TotalSeconds);
});

// Endpoint de métricas Prometheus
app.MapMetrics();

// Endpoints
app.MapGet("/health", () => Results.Ok(new { status = "healthy", timestamp = DateTime.UtcNow }));

app.MapGet("/orders", () =>
{
    var orders = new[]
    {
        new { id = 1, product = "Widget A", quantity = 10, price = 29.99 },
        new { id = 2, product = "Widget B", quantity = 5, price = 49.99 },
        new { id = 3, product = "Widget C", quantity = 20, price = 9.99 }
    };
    return Results.Ok(orders);
});

app.MapGet("/checkout", async (int? sleepMs, bool? fail) =>
{
    if (sleepMs.HasValue && sleepMs.Value > 0)
    {
        await Task.Delay(sleepMs.Value);
    }

    if (fail.HasValue && fail.Value)
    {
        return Results.Problem(
            detail: "Simulated checkout failure",
            statusCode: 500,
            title: "Checkout Error");
    }

    return Results.Ok(new
    {
        status = "completed",
        orderId = Guid.NewGuid().ToString("N")[..8],
        timestamp = DateTime.UtcNow
    });
});

var port = Environment.GetEnvironmentVariable("PORT") ?? "8080";
app.Run($"http://0.0.0.0:{port}");
