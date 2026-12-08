using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class EntityFx : MonoBehaviour
{
    private SpriteRenderer sr;
    [Header("特效")]
    [SerializeField] private Material hitmat;
     private Material originMat;

    void Start()
    {
        sr = GetComponentInChildren<SpriteRenderer>();
        originMat = sr.material;
    }
    private IEnumerator FlashFx()
    {
        sr.material = hitmat;
        InvokeRepeating("RedColorBlink", 0, .05f); //红色特效交替
        yield return new WaitForSeconds(.2f);
        CancelRedBlink();
        sr.material =originMat;
    }
    private  void RedColorBlink()
    {
        if(sr.color != Color.white)
        {
            sr.color = Color.white;
        }
        else
        {
            sr.color = Color.red;
        }
    }
    private void CancelRedBlink()
    {
        CancelInvoke();
        sr.color = Color.white;
    }
    void Update()
    {
        
    }
}
