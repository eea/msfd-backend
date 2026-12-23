FROM eeacms/plone-backend:6.1.7-5

ENV GRAYLOG_FACILITY=wise-plone
ENV SECURITY_POLICY_IMPLEMENTATION=C 
ENV VERBOSE_SECURITY=off
ENV DEFAULT_ZPUBLISHER_ENCODING=utf-8

COPY requirements.txt constraints.txt /app/

# Install wkhtmltopdf and dependencies
# wise.msfd's PDF reports call /plone/instance/parts/wkhtmltopdf/wkhtmltopdf (pdfkit, with toc/cover/footer,
# so it needs a "patched qt" build). 0.12.6.1-3 has bookworm builds for amd64 and arm64 and uses the
# system libssl3, so no libssl1.1 is needed.
ARG TARGETARCH
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    curl gcc g++ make freetds-dev libssl-dev libffi-dev unixodbc-dev \
    xvfb fonts-dejavu-core fontconfig \
    && curl "https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6.1-3/wkhtmltox_0.12.6.1-3.bookworm_${TARGETARCH}.deb" \
    -fL -o /tmp/wkhtmltox.deb \
    && apt-get install -y --no-install-recommends /tmp/wkhtmltox.deb \
    && rm /tmp/wkhtmltox.deb \
    && mkdir -p /plone/instance/parts/wkhtmltopdf \
    && cp /usr/local/bin/wkhtmltopdf /plone/instance/parts/wkhtmltopdf/wkhtmltopdf \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Ensure build isolation subprocesses also honor constraints (pymssql/Cython)
ENV PIP_CONSTRAINT=/app/constraints.txt

# Install Python packages
RUN ./bin/pip install -r requirements.txt -c constraints.txt ${PIP_PARAMS} \
    && find /app -not -user plone -exec chown -h plone:plone {} \+
