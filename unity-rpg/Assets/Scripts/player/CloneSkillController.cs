using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class CloneSkillController : MonoBehaviour
{
    private SpriteRenderer sr;
    private Animator anim;
    private Transform closestEnemy;
    private float facingdir = 1;
    [Header("¿ËÂ¡ÐÅÏ¢")]
    [SerializeField] private float colorlosingSpeed;
    private float cloneTimer;
    public Transform AttackCheck;
    public float AttackCheckRadius;
    [SerializeField] protected LayerMask attackTargetLayer;
    private void Awake()
    {
        sr = GetComponent<SpriteRenderer>();
        anim = GetComponent<Animator>();
    }
    private void Update()
    {
        cloneTimer -= Time.deltaTime;
        if(cloneTimer < 0)
        {
            sr.color = new Color(1, 1, 1, sr.color.a - (Time.deltaTime * colorlosingSpeed));
            if(sr.color.a <= 0)
            {
                Destroy(gameObject);
            }
        }
    }
    public void SetUpClone(Transform newtransform,float cloneDuration, bool canAttack)
    {
        if (canAttack)
        {
            anim.SetInteger("AttackNumber", Random.Range(1, 3));
        }
        transform.position = newtransform.position;
        cloneTimer = cloneDuration;
        FacingClosestTarget();
    }
    public void AttackTrigger()
    {
        Collider2D[] colliders = Physics2D.OverlapCircleAll(AttackCheck.position, AttackCheckRadius,attackTargetLayer);
        foreach (Collider2D col in colliders)
        {
            OnAttackHit(col);
        }
    }
    private  void OnAttackHit(Collider2D target)
    {
        if (target.TryGetComponent(out Entity entity))
        {
           
                entity.GetDamage(facingdir);    
        }
    }
    public void AttackOver()
    {

    }
    
    private void FacingClosestTarget()
    {
        float closestdistance = Mathf.Infinity;
        Collider2D[] colliders = Physics2D.OverlapCircleAll(transform.position, 10,attackTargetLayer);
        foreach (var hit in colliders)
        {
            if (hit.GetComponent<Enemy>() != null)
            {
                float distanceToEnemy = Vector2.Distance(transform.position, hit.transform.position);
                if (distanceToEnemy < closestdistance)
                {
                    closestdistance = distanceToEnemy;
                    closestEnemy = hit.transform;
                }
            }
        }
            if (closestEnemy != null)
            {
                if (transform.position.x > closestEnemy.position.x)
                {
                    facingdir = -facingdir;
                    transform.Rotate(0, 180, 0);
                }
            }
        
    }
    
}
