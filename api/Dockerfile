FROM muonsoft/openapi-mock

COPY openapi.yaml /etc/openapi/openapi.yaml

ENV OPENAPI_MOCK_SPECIFICATION_URL=/etc/openapi/openapi.yaml \
    OPENAPI_MOCK_USE_EXAMPLES=exclusively

EXPOSE 8080

HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:8080/healthz || exit 1
