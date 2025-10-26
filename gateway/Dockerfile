FROM kong:3.9

USER root

COPY kong-local.yml /usr/local/kong/declarative/kong-local.yml
COPY kong-aws.yml /usr/local/kong/declarative/kong-aws.yml

USER kong

ENV KONG_DATABASE=off \
    KONG_DECLARATIVE_CONFIG=/usr/local/kong/declarative/kong.yml \
    KONG_PROXY_ACCESS_LOG=/dev/stdout \
    KONG_ADMIN_ACCESS_LOG=/dev/stdout \
    KONG_PROXY_ERROR_LOG=/dev/stderr \
    KONG_ADMIN_ERROR_LOG=/dev/stderr \
    KONG_LOG_LEVEL=info

EXPOSE 8000 8443 8001 8444

HEALTHCHECK --interval=10s --timeout=5s --start-period=10s --retries=3 \
  CMD kong health || exit 1
