# Coolify Setup for Dinerzflow Backend

To run background jobs (Sidekiq) in production using Coolify, follow these steps to set up the **Web Server** and the **Worker**.

## 1. Prerequisites
- A **Redis** resource created in Coolify (e.g., `redis-dinerzflow`).
- A **PostgreSQL** resource created in Coolify (e.g., `db-dinerzflow`).

## 2. Web Server Setup (API)
This handles your API requests.
- **Service Type**: Application
- **Build Pack**: Dockerfile
- **Env Variables**:
  - `DATABASE_URL`: `postgres://user:pass@db-dinerzflow:5432/db`
  - `REDIS_URL`: `redis://redis-dinerzflow:6379/1`
  - `RAILS_MASTER_KEY`: Your master key
- **Start Command**: (Keep default from Dockerfile)
  ```bash
  ./bin/thrust ./bin/rails server
  ```

## 3. Worker Setup (Sidekiq)
This processes the webhooks and other background tasks.
- **Create a New Application**: Point it to the same repository and branch.
- **Build Pack**: Dockerfile
- **Env Variables**: (Copy all from Web Server)
  - `DATABASE_URL`
  - `REDIS_URL`
  - `RAILS_MASTER_KEY`
- **Start Command**: Overwrite the default command to start Sidekiq instead:
  ```bash
  bundle exec sidekiq
  ```
- **Health Check**: Disable or set to a custom check, as Sidekiq does not listen on an HTTP port.

## 4. Verification
Once both are running:
1. Check the logs of the `Dinerzflow Worker` application. You should see the Sidekiq starting banner.
2. When you distribute vouchers in the system, the `Dinerzflow Worker` logs will show `Webhooks::DispatchJob` being processed.

---

**Note**: If you change the code, both the Web Server and the Worker must be redeployed to ensure they are running the same version of the application code.
