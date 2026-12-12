# syntax=docker/dockerfile:1
# check=error=true

# Latest version: https://github.com/astral-sh/uv/releases
FROM ghcr.io/astral-sh/uv:0.13.15-python3.15-alpine3.23 AS uv

# Latest version: https://hub.docker.com/_/python/tags
FROM python:3.14.11-alpine3.25 AS ansible

ENV HOME=/home

WORKDIR /workspace

COPY --from=uv /usr/local/bin/uv /usr/local/bin/uv

COPY pyproject.toml uv.lock ./

SHELL ["/bin/ash", "-eo", "pipefail", "-c"]

RUN apk add --no-cache --no-progress \
        bash~=5.3 \
        curl~=8.23 \
        openssl~=3.5 \
        git~=2.56 \
        openssh-client-default~=10.6 \
        jq~=1.8 \
        gnupg~=2.5 \
        pass~=1.7 \
        rsync~=3.5 \
        sshpass~=1.10 \
        sudo~=1.9 \
        unzip~=6.0 \
        docker-cli~=29.10 \
        sops~=3.12 \
    && chmod 777 -R "$HOME" \
    && seq 500 1999 | awk '{printf "user:x:%d:%d::/home:/sbin/nologin\n",$1,$1}' >> /etc/passwd \
    && UV_PROJECT_ENVIRONMENT=/opt/venv uv sync --frozen --no-dev \
    && rm pyproject.toml uv.lock

COPY files/ansible /

ENV PATH="/opt/venv/bin:$PATH"

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["bash"]

FROM ansible AS k8s

ARG TARGETARCH

# Latest version of Kubectl at the moment: https://dl.k8s.io/release/stable.txt
ARG KUBECTL_VERSION=v1.37.4
ARG KUBECTL_SHA256_AMD64=dbb78632a3ce9f64c5dbe98bf4200d3063ef67f806745cdf95caf0e1497f4ca8
ARG KUBECTL_SHA256_ARM64=266da77a984d697e61062c7e37ddfee81b95804913ea7e564a9188a04784d871

# Latest version of kubectx/kubens at the moment: https://api.github.com/repos/ahmetb/kubectx/releases/latest
ARG KUBECTX_VERSION=v0.11.0
ARG KUBECTX_SHA256_AMD64=08e031c54fbffb3f100e904e4eae94bba2730fedf4869921fda79e4d7a8f5d4c
ARG KUBECTX_SHA256_ARM64=1dac2072216689e773325cb7587b858ea7415706ebcf04e23bf80e7e70555340
ARG KUBENS_SHA256_AMD64=326c021c7b35468ed9a187b361198d0f22ae32828139c65eb6670c0d8301cc09
ARG KUBENS_SHA256_ARM64=37058abe82ef20c93b44f3dc8ca2382dbb95d416cec958fbf7b8f79f011be86c

# Latest version of Helm at the moment: https://api.github.com/repos/helm/helm/releases/latest
ARG HELM_VERSION=v4.3.2
ARG HELM_SHA256_AMD64=d1c0278d46beab79582d7e50f5b3dc206944ba8e577cde618513fd07daa53983
ARG HELM_SHA256_ARM64=df31cb61680ef728f82c770e5280dd565617bee6b039d37e85c677288be4bbb0

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]

    # get kubectl
RUN case "${TARGETARCH}" in \
        amd64) KUBECTX_ARCH=x86_64; KUBECTL_SHA256="${KUBECTL_SHA256_AMD64}"; KUBECTX_SHA256="${KUBECTX_SHA256_AMD64}"; KUBENS_SHA256="${KUBENS_SHA256_AMD64}"; HELM_SHA256="${HELM_SHA256_AMD64}" ;; \
        arm64) KUBECTX_ARCH=arm64;  KUBECTL_SHA256="${KUBECTL_SHA256_ARM64}"; KUBECTX_SHA256="${KUBECTX_SHA256_ARM64}"; KUBENS_SHA256="${KUBENS_SHA256_ARM64}"; HELM_SHA256="${HELM_SHA256_ARM64}" ;; \
    esac \
    && curl -fsSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/${TARGETARCH}/kubectl" \
    && echo "${KUBECTL_SHA256} */usr/local/bin/kubectl" | sha256sum -c - \
    && chmod +x /usr/local/bin/kubectl \
    # get kubectx
    && curl -fsSLo /tmp/kubectx.tar.gz "https://github.com/ahmetb/kubectx/releases/download/${KUBECTX_VERSION}/kubectx_${KUBECTX_VERSION}_linux_${KUBECTX_ARCH}.tar.gz" \
    && echo "${KUBECTX_SHA256} */tmp/kubectx.tar.gz" | sha256sum -c - \
    && tar -xf /tmp/kubectx.tar.gz -C /usr/local/bin kubectx \
    && chmod +x /usr/local/bin/kubectx \
    # get kubens
    && curl -fsSLo /tmp/kubens.tar.gz "https://github.com/ahmetb/kubectx/releases/download/${KUBECTX_VERSION}/kubens_${KUBECTX_VERSION}_linux_${KUBECTX_ARCH}.tar.gz" \
    && echo "${KUBENS_SHA256} */tmp/kubens.tar.gz" | sha256sum -c - \
    && tar -xf /tmp/kubens.tar.gz -C /usr/local/bin kubens \
    && chmod +x /usr/local/bin/kubens \
    # get helm
    && curl -fsSLo /tmp/helm.tar.gz "https://get.helm.sh/helm-${HELM_VERSION}-linux-${TARGETARCH}.tar.gz" \
    && echo "${HELM_SHA256} */tmp/helm.tar.gz" | sha256sum -c - \
    && tar -xf /tmp/helm.tar.gz -C /usr/local/bin --strip-components=1 "linux-${TARGETARCH}/helm" \
    && chmod +x /usr/local/bin/helm \
    && rm -rf /tmp/*

COPY files/ansiblek8s /
