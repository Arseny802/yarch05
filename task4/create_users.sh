#!/bin/bash

function error_message() {
 echo "Ошибка: $1"
 exit 1
}

# Проверка наличия утилиты kubectl
if ! command -v kubectl &> /dev/null; then
 error_message "Утилита kubectl не найдена. Установите kubectl и повторите попытку."
fi

# Проверка передачи аргументов
if [ "$#" -ne 2 ]; then
 error_message "Необходимо указать два аргумента: username и userrole."
fi

# Создание директории для пользователей
USERS_DIR="./tmp"
mkdir -p $USERS_DIR

# Получение информации о кластере
CLUSTER_NAME=$(kubectl config view --minify -o jsonpath='{.clusters[0].name}')
CLUSTER_SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')

USERNAME=$1
USERROLE=$2
FILE=$USERS_DIR/$USERNAME-$USERROLE
CLUSTER_CA=$USERS_DIR/$CLUSTER_NAME-ca.crt

kubectl config view --raw --minify --flatten \
  -o jsonpath='{.clusters[].cluster.certificate-authority-data}' \
  | base64 -d > $CLUSTER_CA

# Создание приватного ключа
openssl genrsa -out $FILE.key 2048

# Создание запроса на сертификат
openssl req -new -key $FILE.key -out $FILE.csr \
  -subj "/C=RU/ST=UNDEFINED/L=UNDEFINED/O=UNDEFINED/CN=${USERNAME}"
if [ $? -ne 0 ]; then
 error_message "Ошибка при создании сертификата."
fi

# Создание Kubernetes CSR
cat <<EOF > $FILE-csr.yaml
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ${USERNAME}
spec:
  request: $(cat $FILE.csr | base64 | tr -d '\n')
  signerName: kubernetes.io/kube-apiserver-client
  usages:
  - client auth
EOF

# Применение и одобрение CSR
kubectl apply -f $FILE-csr.yaml
kubectl certificate approve ${USERNAME}

# Получение сертификата
kubectl get csr ${USERNAME} -o jsonpath='{.status.certificate}' | base64 -d > $FILE.crt

cat <<EOF > $FILE-kubeconfig.yaml
apiVersion: v1
kind: Config
clusters:
- cluster:
    server: $CLUSTER_SERVER
    certificate-authority-data: $(cat $CLUSTER_CA | base64 | tr -d '\n')
  name: $CLUSTER_NAME
users:
- name: $USERNAME
  user:
    client-certificate-data: $(cat $FILE.crt | base64 | tr -d '\n')
    client-key-data: $(cat $FILE.key | base64 | tr -d '\n')
contexts:
- context:
    cluster: $CLUSTER_NAME
    user: $USERNAME
  name: ${USERNAME}@${CLUSTER_NAME}
current-context: ${USERNAME}@${CLUSTER_NAME}
EOF
