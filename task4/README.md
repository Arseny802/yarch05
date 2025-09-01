# Инструция по запуску

## Окружение:
```bash
minikube start
eval $(minikube docker-env)
```

## Создание RBAC и пользователей:
```bash
kubectl apply -f create_roles.yaml

./create_users.sh Bob admin-role
./create_users.sh Alice configurator-role
./create_users.sh user123 viewer-role

kubectl apply -f bind_users_to_roles.yaml
```

## Проверка:
```bash
kubectl get roles
kubectl get rolebindings

# Могут все
kubectl auth can-i get pods --as Bob
kubectl auth can-i get pods --as Alice
kubectl auth can-i get pods --as user123

# Может только Bob и Alice
kubectl auth can-i create deployments --as Bob
kubectl auth can-i create deployments --as Alice
kubectl auth can-i create deployments --as user123

# Может только Bob
kubectl auth can-i create pods --as Bob
kubectl auth can-i create pods --as Alice
kubectl auth can-i create pods --as user123
```
