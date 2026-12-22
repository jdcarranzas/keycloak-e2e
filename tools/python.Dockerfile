# Python tools for `just format`, `lint` and `types`: ruff, yamllint, pyright, plus the libraries the
# repository's Python code imports, so pyright resolves them. Versions fixed here (KC-05).
FROM python:3.12.12-slim-bookworm@sha256:593bd06efe90efa80dc4eee3948be7c0fde4134606dd40d8dd8dbcade98e669c
COPY verification/system/system-tests/requirements.txt /tmp/system-tests.txt
RUN pip install --no-cache-dir --root-user-action=ignore \
      ruff==0.14.10 yamllint==1.37.1 "pyright[nodejs]==1.1.407" \
      markdown==3.9 python-pptx==1.0.2 \
      -r /tmp/system-tests.txt \
 && pyright --version
ENV PYRIGHT_PYTHON_FORCE_VERSION=1.1.407 PYRIGHT_PYTHON_IGNORE_WARNINGS=1
WORKDIR /repo
