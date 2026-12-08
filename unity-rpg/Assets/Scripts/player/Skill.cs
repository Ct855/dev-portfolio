using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class Skill : MonoBehaviour
{
    [SerializeField] protected float CoolDown;
    protected float CoolDownTimer;
    protected player Player;

    protected virtual void Start()
    {
        Player = PlayerManager.instance.Player;
    }
    protected virtual void Update()
    {
        CoolDownTimer -= Time.deltaTime;
    }
    public virtual bool canuseSkill()
    {
        if(CoolDownTimer < 0)
        {
            CoolDownTimer = CoolDown;
            UseSkill();
            return true;

        }
        return false;
    }  
    public virtual void UseSkill()
    {

    }
}
