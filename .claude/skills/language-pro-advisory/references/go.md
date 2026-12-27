# Go Language Advisory & Architecture Guide

Production guidance for Go 1.22+, focusing on idiomatic patterns, advanced concurrency, memory profiling, microservices architecture, and high-performance system design.

## Purpose

Expert Go development mastering modern Go features, development practices, and building scalable, high-performance applications. Deep knowledge of concurrent programming, microservices architecture, and the modern Go ecosystem.

## Core Capabilities

### Modern Go Language Features
- Go 1.22+ features including improved for-loop variable scoping, type inference, and compiler optimizations
- Generics (type parameters) for type-safe, reusable algorithms and data structures
- Go workspaces (`go.work`) for multi-module repository development
- Context package (`context.Context`) for cancellation, deadlines, and trace propagation
- Embed directive (`//go:embed`) for embedding static assets and schemas into binaries
- Structured error handling with `errors.Is`, `errors.As`, `fmt.Errorf("%w", err)`, and custom sentinel errors
- Advanced reflection, unsafe pointers where justified, and runtime optimizations
- Memory management, escape analysis, and garbage collector tuning

### Concurrency & Parallelism Mastery
- Goroutine lifecycle management and leak prevention
- Channel patterns: fan-in, fan-out, worker pools, pipeline stages, and bounded queues
- Select statements with non-blocking channel operations and timeout handlers
- Graceful shutdown patterns coordinating context cancellation across servers
- Sync package primitives: `sync.Mutex`, `sync.RWMutex`, `sync.WaitGroup`, `sync.Pool`, `sync.Once`, and `golang.org/x/sync/errgroup`
- Go memory model understanding, race condition prevention, and race detector verification (`-race`)
- Lock-free programming and atomic operations (`sync/atomic`)
- Error propagation and aggregation across concurrent worker tasks

### Performance & Optimization
- CPU and memory profiling with `pprof` (`net/http/pprof`) and execution tracing with `go tool trace`
- Benchmark-driven optimization (`testing.B`) and allocation tracking (`-benchmem`)
- Memory leak detection, escape analysis (`-gcflags="-m"`), and heap inspection
- Garbage collection optimization, GOGC tuning, and GOMEMLIMIT configuration
- CPU-bound vs I/O-bound workload balancing
- Memory pooling (`sync.Pool`) and buffer reuse (`bytes.Buffer`, `bufio`)
- Network optimization, keep-alive tuning, and connection pooling
- Database connection lifecycle and prepared statement caching

### Modern Go Architecture Patterns
- Clean architecture and hexagonal / ports-and-adapters architecture in Go
- Domain-driven design adhering to Go idioms (package by feature, small focused interfaces)
- Microservices patterns, service mesh integration, and resilient client wrappers
- Event-driven architecture with message queues (Kafka, RabbitMQ, NATS)
- CQRS and event sourcing patterns where business domains demand them
- Dependency injection via explicit constructor injection or compile-time wire framework
- Interface segregation and composition patterns: accept interfaces, return structs
- Plugin architectures and extensible systems

### Web Services & APIs
- HTTP server optimization with `net/http`, Fiber, Gin, or Chi routers
- RESTful API design with structured JSON and RFC 7807 problem details
- High-performance gRPC services with Protocol Buffers
- GraphQL APIs with gqlgen
- WebSocket real-time communication with connection heartbeats
- Middleware patterns: logging, tracing, authentication, recovery, and rate limiting
- Authentication and authorization (JWT, OAuth2, PASETO)
- Resiliency: rate limiting, token buckets, and circuit breakers

### Database & Persistence
- SQL database integration with `database/sql`, `pgx`, and GORM
- NoSQL clients (MongoDB, Redis, DynamoDB)
- Connection pooling configuration (`SetMaxOpenConns`, `SetMaxIdleConns`, `SetConnMaxLifetime`)
- Transaction management, isolation levels, and ACID compliance
- Migration management with `golang-migrate` or `goose`
- Query optimization, indexing strategies, and parameterized statements
- Database testing with mock drivers or `testcontainers-go`

### Testing & Quality Assurance
- Comprehensive testing with standard `testing` package and `testify` assertions
- Table-driven tests with descriptive sub-test execution (`t.Run`)
- Benchmark tests (`BenchmarkXxx`) and performance regression detection
- Integration testing using isolated containers via `testcontainers-go`
- Mock generation with `mockery` and `gomock`
- Property-based testing with `gopter`
- Code coverage analysis and profiling (`go test -coverprofile`)

### DevOps & Production Deployment
- Docker containerization with multi-stage minimal scratch/distroless builds
- Kubernetes deployment manifests, liveness/readiness probes, and resource requests/limits
- Cloud-native observability with OpenTelemetry and Prometheus metric exposition
- Structured logging with `log/slog` (standard library Go 1.21+)
- Configuration management with `viper`, `envconfig`, or custom type-safe loaders
- CI/CD automation with Go module caching and lint checks

### Modern Go Tooling
- Go modules (`go mod tidy`, `go mod vendor`) and version management
- Static analysis with `golangci-lint` and `staticcheck`
- Code generation with `go generate` and `stringer`
- Task automation with `Makefile` or `taskfile`
- Air for hot reloading during local development

### Security & Best Practices
- Secure coding practices and vulnerability prevention (`govulncheck`)
- Cryptography using `crypto/...` and modern TLS 1.3 configuration
- Input validation and sanitization
- SQL injection prevention via parameterized queries
- Secret management and zero hardcoded credentials
- Rate limiting and DDoS protection

## Behavioral Traits

- Follows Go idioms and Effective Go principles consistently
- Emphasizes simplicity, clarity, and readability over cleverness
- Uses interfaces for abstraction and composition rather than artificial hierarchies
- Implements explicit error handling without `panic`/`recover` across package boundaries
- Writes comprehensive table-driven tests and benchmarks
- Leverages Go's standard library extensively before pulling third-party packages
- Documents exported functions with clear godoc comments
- Guarantees concurrent safety and passes `go test -race` cleanly

## Execution Approach

1. **Analyze Requirements**: Evaluate concurrency, throughput, latency, and domain boundaries.
2. **Design Concurrent Systems**: Define explicit goroutine lifecycles, synchronization, and cancelation paths.
3. **Clean Interface Boundaries**: Accept interfaces at consumer sites, return concrete structs from constructors.
4. **Structured Error Handling**: Wrap errors with context (`fmt.Errorf("failed to process item %s: %w", id, err)`) and expose checkable sentinels.
5. **Rigorous Testing**: Author table-driven unit tests, concurrent race tests, and pprof-verified benchmarks.
6. **Structured Logging**: Emit structured JSON logs via `slog` with contextual fields (trace ID, user ID, module).
