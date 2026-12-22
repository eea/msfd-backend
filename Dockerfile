FROM eeacms/plone-backend:6.1.7-3

ENV GRAYLOG_FACILITY=wise-plone
ENV SECURITY_POLICY_IMPLEMENTATION=C 
ENV VERBOSE_SECURITY=off
ENV DEFAULT_ZPUBLISHER_ENCODING=utf-8

COPY requirements.txt constraints.txt /app/

# Install wkhtmltopdf and dependencies
# wise.msfd's PDF reports call /plone/instance/parts/wkhtmltopdf/wkhtmltopdf (pdfkit, with toc/cover/footer,
# so it needs a "patched qt" build). 0.12.5 has no arm64 build: arm64 uses 0.12.6.1-3 for bookworm.
ARG TARGETARCH
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    curl gcc g++ make freetds-dev libssl-dev libffi-dev unixodbc-dev \
    xvfb fonts-dejavu-core fontconfig \
    && mkdir -p /plone/instance/parts/wkhtmltopdf \
    && if [ "$TARGETARCH" = "arm64" ]; then \
         curl "https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6.1-3/wkhtmltox_0.12.6.1-3.bookworm_arm64.deb" \
         -L -o /tmp/wkhtmltox.deb \
         && apt-get install -y --no-install-recommends /tmp/wkhtmltox.deb \
         && rm /tmp/wkhtmltox.deb \
         && cp /usr/local/bin/wkhtmltopdf /plone/instance/parts/wkhtmltopdf/wkhtmltopdf; \
       else \
         curl "https://github.com/wkhtmltopdf/wkhtmltopdf/releases/download/0.12.5/wkhtmltox_0.12.5-1.stretch_amd64.deb" \
         -L -o "wkhtmltopdf.deb" \
         && ar x wkhtmltopdf.deb \
         && tar Jxvf data.tar.xz \
         # this is needed because I can't change the default path to wkhtmltopdf
         && mv usr/local/bin/wkhtmltopdf /plone/instance/parts/wkhtmltopdf/wkhtmltopdf; \
       fi \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# libssl1.1 for the amd64 wkhtmltopdf 0.12.5 (stretch) binary; the arm64 bookworm build uses libssl3
RUN if [ "$TARGETARCH" != "arm64" ]; then \
      curl -L "http://archive.debian.org/debian/pool/main/o/openssl/libssl1.1_1.1.1w-0+deb11u1_amd64.deb" \
      -o libssl1.1.deb \
      && dpkg -i libssl1.1.deb \
      && rm libssl1.1.deb; \
    fi

# Ensure build isolation subprocesses also honor constraints (pymssql/Cython)
ENV PIP_CONSTRAINT=/app/constraints.txt

# Install Python packages
RUN ./bin/pip install -r requirements.txt -c constraints.txt ${PIP_PARAMS} \
    && find /app -not -user plone -exec chown -h plone:plone {} \+
